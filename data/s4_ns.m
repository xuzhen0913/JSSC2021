% Stage 4: noise-shaping loop around the SAR core, schematic netlists S4_ns1 (EF + SNC) and S4_ns2 (+ CIFF).
% Run inside data. Every stream holds the 11 output bits D10..D0 (D10 = first decision = MSB); the analogue value
% is rebuilt from these bits alone. res_uV is the residue at the amplifier input (VX1) after the last decision: a
% simulator probe that is only used to measure the loop coefficients, never for the rebuilt output.
%   s4_cal                       calibration sequence: 1024 points, 107.4 kHz, noise off, loop on
%   s4_cal_noise<j>              calibration sequence with transient noise: 512 points, 97.7 kHz, phase 37 + 90 (j - 1) deg
%   s4_eval_<mode>               evaluation sequence: 512 points, 136.7 kHz, noise off
%   s4_eval_<mode>_noise<j>      the same with Spectre transient noise, one file per set of noise seeds
%   s4_src_<group>_<j>           evaluation sequence in mode ns with the transient noise of one group of devices only
%                                (the third harmonic of these rows: rebuilt with the weights of the noise-free calibration)
%   s4_ciff_*                    the same files for S4_ns2 (its own calibration sequence and weights)
% mode: sar = FIDA never fired (plain SAR), snc = only the kT/C cancellation, ef = only the error feedback,
%       ns = both. The modes differ only in the clocks of the testbench.
% Digital weight calibration, not machine learning: offset and bit weights are solved by least squares from the
% calibration sequence and applied unchanged to the evaluation sequences. The quantisation noise is shaped, so the
% fit only uses the signal band. Evaluation sequences without noise use the weights of the noise-free calibration
% sequence, those with noise the weights of the noisy calibration sequences (all records in one fit): the noise of the
% switches shifts the effective weights of the upper bits by a few 100 uV.
% The shaped quantisation noise is not periodic in the record. Without a window the step between the last and the
% first sample leaks into the signal band and hides everything below about -105 dBc per bin, so the fit and all
% spectra use a Hann window: the tone then occupies three bins, bins 0 and 1 belong to the offset, and the noise found
% in the remaining in-band bins is scaled up to the full 625 kHz.
fs=10e6; osr=8; n=512; k=7; amp=1.07;
% --- noise sources of the calculation (differential rms); the kT/C terms follow from the capacitances below ---
kT=1.380649e-23*300;
vcmp=284.5e-6;                              % comparator input noise (stage 3)
vamp=29.5e-6;                               % FIDA input noise per firing (testbench of the FIDA alone)
% caps: top plate to ground (CDAC included), VX1 to ground, CEF (capacitance table of the netlist, fF)
steps=struct('pre',{'','ciff_'},'modes',{["sar","snc","ef","ns"],["ef","ns"]}, ...
    'label',{["SAR","SAR + SNC","SAR + EF","SAR + EF + SNC"],["SAR + EF + CIFF","SAR + EF + SNC + CIFF"]}, ...
    'caps',{[459.5 67.3 1120.7],[459.5 83.0 1120.7]});
rows={}; spec=struct(); src={};
for s=1:2
    pre=steps(s).pre;
    if ~isfile(['s4_' pre 'cal.csv']), continue, end
    beta=weights({loadBits(['s4_' pre 'cal.csv'],1024)},11,1.075,37,osr);
    cals={}; j=1;
    while isfile(sprintf('s4_%scal_noise%d.csv',pre,j)), cals{j}=loadBits(sprintf('s4_%scal_noise%d.csv',pre,j),n); j=j+1; end
    betaN=beta; if ~isempty(cals), betaN=weights(cals,5,1.075,37+90*(0:numel(cals)-1),osr); end
    writetable(table(["offset";"D"+string((10:-1:0)')],beta,betaN,'VariableNames',{'term','weight_V','weight_noisy_calibration_V'}),['s4_' pre 'weights.csv'])
    C=steps(s).caps*1e-15; CT=C(1); CX=C(2); CE=C(3);
    vktc=sqrt(2*kT*(CT+CE)/(CT*CX+CE*(CT+CX)));     % kT/C noise at VX1 when both reset switches open
    % share of a frozen error at VX1 that the cancellation removes: CSNC is a copy of CFIR2, so it is the measured a2
    [bits,res,cmp]=loadBits(sprintf('s4_%seval_ns.csv',pre),n);
    full=loopfit(bits,res,cmp,k);
    % First-order estimates of the noise that the switched capacitors add (white, differential rms at VX1)
    CF=[16 8 8]*6.16e-15; Cp=8e-15; G=15.5; a=full.a;     % CFIR1, CFIR2, CSNC; parasitic of one plate; FIDA gain
    share=sum(CF)/(CE+sum(CF));                           % reset noise of CEF: the share that CSNC cannot see
    fir=@(g) sqrt(2*sum((g/(2*G)).^2*kT./CF(1:numel(g))));               % kT/C of the capacitors when they leave the FIDA
    CEe=CE+CT*CX/(CT+CX); dt=CT*CX+(CE+sum(CF))*(CT+CX);
    loop=CT/(CT+CX)*sqrt(2*kT*sum(CF)/(CEe*(CEe+sum(CF))));              % kT/C left on CEF when the capacitors leave it ...
    par=sqrt(2*3*kT*Cp)*hypot(CT+CE+sum(CF),CE+sum(CF))/dt;              % ... and left by the parasitics of their plates
    rel=hypot(loop,par);
    wb=linspace(0,pi/osr,2000); zb=exp(-1j*wb);
    ref=@(v) v/full.k/sqrt(osr); est=struct();            % in-band rms referred to the input
    est.amp=ref(vamp*sqrt(a(2)^2+mean(abs(a(1)-a(2)*zb).^2)));           % SNC firing, then the residue through both FIR taps
    est.cmp=ref(vcmp*sqrt(mean(abs(1-a(1)*zb+a(2)*zb.^2).^2)));          % shaped by the error feedback
    est.efrx=ref(vktc*share); est.efs=ref(fir([a(1) a(2) a(2)])); est.efh=ref(rel);
    est.ef=norm([est.efrx est.efs est.efh]);
    est.all=norm([est.amp est.cmp est.ef]);
    for m=1:numel(steps(s).modes)
        mode=steps(s).modes(m); name=steps(s).label(m);
        file=sprintf('s4_%seval_%s',pre,mode);
        if ~isfile([file '.csv']), continue, end
        [bits,res,cmp]=loadBits([file '.csv'],n);
        % loop coefficients from the residues of the noise-free run, then the behavioural model with them
        L=loopfit(bits,res,cmp,k);
        sig=struct('ktc',vktc/L.k,'cmp',vcmp/L.k/(1-L.lam),'amp',vamp/L.k,'snc',0,'ef',any(mode==["ef","ns"]),'sc',0);
        if any(mode==["snc","ns"]), sig.snc=1-share; end
        if mode=="ef", sig.sc=hypot(fir(a),rel)/L.k; elseif mode=="ns", sig.sc=hypot(fir([a a(2)]),rel)/L.k; elseif mode=="snc", sig.sc=fir([0 0 a(2)])/L.k; end
        w=beta(2:end);
        calcQ=model(n,k,amp,L.a,w,L.pole,L.g,sig,false,20);
        calcN=model(n,k,amp,L.a,w,L.pole,L.g,sig,true,40);
        [q,dbq]=metrics([ones(n,1),bits]*beta,k,osr);
        P=[]; P0=[]; j=1;
        while isfile(sprintf('%s_noise%d.csv',file,j))
            b=[ones(n,1),loadBits(sprintf('%s_noise%d.csv',file,j),n)];
            [~,~,z]=metrics(b*betaN,k,osr); [~,~,z0]=metrics(b*beta,k,osr);
            P=[P,z]; P0=[P0,z0]; j=j+1;
        end
        key=char(pre+mode);
        spec.(key).quiet=dbq; spec.(key).label=name; spec.(key).q=q(1); spec.(key).n=NaN;
        if isempty(P)
            sim=[NaN NaN NaN]; sim0=sim; sets=0;
        else
            z=mean(P,2); sets=size(P,2);
            [sim,dbn]=fromPower(z,k,osr); sim0=fromPower(mean(P0,2),k,osr);
            spec.(key).noise=dbn; spec.(key).n=sim(1);
        end
        rows(end+1,:)={char(name),L.k,L.a(1),L.a(2),L.pole,L.g,L.rms*1e6,calcQ,q(1),q(3),calcN,sim(1),sim(2),sim(3),sets,sim0(1),sim0(2),sim0(3)};
    end
    % --- where the noise comes from: records with the noise of one group of devices, against first-order estimates ---
    % All values are in-band rms referred to the input. Simulated: noise outside the harmonics, minus that of the
    % noise-free record.
    groups=["amp","cmp","sw","dac","efrx","efs","efh","efi","ef","ef10g","ef60g","ciff","noef","white","all"];
    what=["FIDA, both firings","comparator","input and top-plate switches","reference selectors","EF block: reset switch of VX1", ...
        "EF block: switches that sample CFIR and CSNC","EF block: switches that put CFIR and CSNC across CEF","EF block: clock inverters", ...
        "EF block, all of it","EF block, noise bandwidth 10 GHz instead of 30 GHz","EF block, noise bandwidth 60 GHz instead of 30 GHz","CIFF block","everything but the EF block","every source, flicker part left out","every source"];
    [~,~,zq]=metrics([ones(n,1),loadBits(sprintf('s4_%seval_ns.csv',pre),n)]*beta,k,osr);
    [nq,~]=noisePart(zq,k,osr);
    for g=1:numel(groups)
        file=sprintf('s4_%ssrc_%s',pre,groups(g)); if groups(g)=="all", file=sprintf('s4_%seval_ns_noise',pre); else, file=[file '_']; end
        P=[]; j=1;
        while isfile(sprintf('%s%d.csv',file,j))
            [~,~,z]=metrics([ones(n,1),loadBits(sprintf('%s%d.csv',file,j),n)]*beta,k,osr); P=[P,z]; j=j+1;
        end
        if isempty(P), continue, end
        [nn,h3]=noisePart(mean(P,2),k,osr);
        e=NaN; if isfield(est,groups(g)), e=est.(groups(g))*1e6; end
        src(end+1,:)={char(steps(s).label(end)),char(what(g)),size(P,2),e,amp/sqrt(2)*sqrt(max(nn-nq,0))*1e6,h3,amp*10^(h3/20)*1e6};
    end
end
T=cell2table(rows,'VariableNames',{'configuration','signal_gain_to_VX1','a1','a2','ciff_pole','ciff_gain','loop_fit_rms_uV','calc_SNDR_noise_off_dB', ...
    'sim_SNDR_noise_off_dB','sim_SFDR_noise_off_dBc','calc_SNDR_noise_on_dB','sim_SNDR_noise_on_dB','sim_SNR_noise_on_dB','sim_SFDR_noise_on_dBc','noise_seed_sets', ...
    'sim_SNDR_noise_on_quiet_cal_dB','sim_SNR_noise_on_quiet_cal_dB','sim_SFDR_noise_on_quiet_cal_dBc'});
T.sim_ENOB_noise_on_bits=(T.sim_SNDR_noise_on_dB-1.76)/6.02;
disp(T)
writetable(T,'s4_metrics.csv')
S=cell2table(src,'VariableNames',{'configuration','noisy_devices','noise_seed_sets','estimated_uV','simulated_uV','third_harmonic_dBc','third_harmonic_uV'});
disp(S)
writetable(S,'s4_noise_sources.csv')
% --- figure: spectra of step 1 ---
col=struct('sar',[.42 .45 .50],'snc',[.55 .42 .75],'ef',[.16 .47 .84],'ns',[.91 .35 .05],'ciff_ns',[.18 .62 .27]);
f=(1:n/2)*fs/n/1e6;
fig=figure('Visible','off','Color','w','Position',[100 100 1280 560]);
tl=tiledlayout(fig,1,2,'TileSpacing','compact','Padding','compact');
for p=1:2
    ax=nexttile(tl); hold(ax,'on')
    patch(ax,[f(1)/1.2 .625 .625 f(1)/1.2],[-140 -140 5 5],[.93 .96 .97],'EdgeColor','none','HandleVisibility','off')
    keys=["sar","ef","ns","ciff_ns"];
    for key=keys
        if ~isfield(spec,key), continue, end
        if p==1, d=spec.(key).quiet; else
            if ~isfield(spec.(key),'noise'), continue, end
            d=spec.(key).noise;
        end
        v=spec.(key).q; if p==2, v=spec.(key).n; end
        plot(ax,f,d(2:end),'-','Color',col.(key),'LineWidth',1.1,'DisplayName',sprintf('%s   %.1f dB',spec.(key).label,v))
    end
    xline(ax,.625,'--','625 kHz','LabelVerticalAlignment','bottom','HandleVisibility','off')
    set(ax,'XScale','log','FontSize',11); grid(ax,'on'); ax.XMinorGrid='off';
    xlim(ax,[f(1)/1.2 5]); ylim(ax,[-140 5])
    xlabel(ax,'Frequency (MHz)'); ylabel(ax,'Power per bin, Hann window (dBc)')
    if p==1, title(ax,'Transient noise off'); else, title(ax,'Transient noise on, also in the calibration (seed sets averaged)'); end
    lg=legend(ax,'Location','northeast'); title(lg,'in-band SNDR')
end
title(tl,sprintf('NS-SAR schematic  |  10 MS/s, OSR 8, %.1f kHz input, %d samples, TT 1.1 V',k*fs/n/1e3,n),'FontSize',13)
exportgraphics(fig,'s4_fft.png','Resolution',170)
close(fig)
% --- figure: calculation against simulation ---
fig=figure('Visible','off','Color','w','Position',[100 100 1120 420]);
tl=tiledlayout(fig,1,2,'TileSpacing','compact','Padding','compact');
names=categorical(T.configuration,T.configuration,'Ordinal',true);
for p=1:2
    ax=nexttile(tl);
    if p==1, Y=[T.calc_SNDR_noise_off_dB,T.sim_SNDR_noise_off_dB]; else, Y=[T.calc_SNDR_noise_on_dB,T.sim_SNDR_noise_on_dB]; end
    b=barh(ax,names,Y,.72); b(1).FaceColor=[.72 .76 .80]; b(2).FaceColor=[.16 .47 .84]; b(1).EdgeColor='none'; b(2).EdgeColor='none';
    ax.YDir='reverse'; xlim(ax,[60 max(100,max(Y(:))+7)]); grid(ax,'on'); ax.YGrid='off'; set(ax,'FontSize',11)
    for j=1:height(T)
        for c=1:2
            if ~isnan(Y(j,c)), text(ax,Y(j,c)+.4,b(c).XEndPoints(j),sprintf('%.1f',Y(j,c)),'FontSize',10,'VerticalAlignment','middle'), end
        end
    end
    xlabel(ax,'In-band SNDR (dB)')
    if p==1, title(ax,'Transient noise off'); legend(ax,{'calculated (behavioural model)','simulated (Spectre)'},'Location','southoutside','Orientation','horizontal');
    else, title(ax,'Transient noise on'); set(ax,'YTickLabel',[]); end
end
exportgraphics(fig,'s4_summary.png','Resolution',170)
close(fig)

function beta=weights(cal,k,amp,phase,osr)
% In-band least squares against the calibration tone (Hann window); the quadrature term absorbs the sampling instant.
% cal: one bit matrix per record of the tone, phase(i) = starting phase of record i; all records share one fit.
A=[]; y=[];
for i=1:numel(cal)
    n=size(cal{i},1);
    theta=2*pi*k*(0:n-1)'/n+deg2rad(phase(i));
    A=[A;lowpass([ones(n,1),cal{i},-cos(theta)],osr)]; y=[y;lowpass(sin(theta),osr)];
end
assert(rank(A)==13)
p=A\y;
beta=p(1:12)*amp/hypot(1,p(13));
end
function y=lowpass(x,osr)
n=size(x,1);
X=fft(x.*hann(n));
bin=min(0:n-1,n:-1:1)';
X(bin>n/(2*osr),:)=0;
y=real(ifft(X));
end
function w=hann(n)
w=.5-.5*cos(2*pi*(0:n-1)'/n);
end
function [bits,res,cmp]=loadBits(path,n)
% bits(:,1) = D10 (MSB) ... bits(:,11) = D0; res: residue at VX1, cmp: residue at the comparator input (S4_ns2 only)
T=readtable(path);
v=string(T.Properties.VariableNames);
assert(isequal(v(1:14),["sample","vin85","D"+string(10:-1:0),"res_uV"]))
assert(height(T)==n && isequal(T.sample,(0:n-1)'))
bits=T{:,3:13}; res=T.res_uV*1e-6; cmp=[];
if numel(v)==15, assert(v(15)=="cmp_uV"), cmp=T.cmp_uV*1e-6; end
assert(all(bits==0 | bits==1,'all'))
end
function L=loopfit(bits,e,c,k)
% Residue at VX1: e[n] = k_s vin - sum w_i b_i[n] + a1 e[n-1] - a2 e[n-2] + offset (least squares; the tone enters as
% sine and cosine). With CIFF the comparator sees e + v, v = voltage across CINT. The parasitic at the comparator
% input divides: v = s - lam e, and the state is s[n] = pole s[n-1] + c e[n-1] + leak[n]. leak is the charge that the
% gate current of the comparator takes from the node behind CINT during the conversion; it is linear in the input and
% the bits of that conversion and is fitted with them. The decisions follow the sign of (1 - lam) e + s, the same as
% e + g (1 - pole) sum pole^j e[n-1-j] with g = c / ((1 - pole)(1 - lam)).
n=numel(e); t=2*pi*k*(0:n-1)'/n; j=(3:n)';
A=[sin(t(j)),cos(t(j)),-bits(j,:),ones(n-2,1),e(j-1),-e(j-2)];
p=A\e(j);
L.k=hypot(p(1),p(2))/1.07; L.a=[p(15),p(16)]; L.rms=std(e(j)-A*p);
L.pole=0; L.g=0; L.lam=0;
if ~isempty(c)
    v=c-e;
    q=[v(j-1),e(j-1),e(j),A(:,1:14)]\v(j);
    L.lam=-q(3); L.pole=q(1);
    L.g=(q(2)-L.pole*L.lam)/((1-L.pole)*(1-L.lam));
end
end
function sndr=model(n,k,amp,a,w,pole,g,sig,noisy,runs)
% Behavioural converter: successive approximation with the calibrated weights, error feedback a = (a1, a2),
% CIFF pole and gain, noise referred to the input: sampling kT/C (the part that the cancellation leaves), FIDA noise
% of both firings, comparator noise, kT/C of the switched capacitors (sc). Mean in-band SNDR (noise power averaged)
% over `runs` phases.
rng(1); osr=8; P=0;
for run=1:runs
    u=amp*sin(2*pi*k*(0:n-1)'/n+2*pi*rand);
    y=zeros(n,1); e1=0; e2=0; v=0;
    for j=-63:n
        x=u(mod(j-1,n)+1);
        if noisy, x=x+randn*sig.ktc*(1-sig.snc)+(sig.snc>0)*randn*sig.amp+randn*sig.sc; end
        r=x+a(1)*e1-a(2)*e2; d=0;
        for i=1:numel(w)
            b=r+v+noisy*randn*sig.cmp>0;
            r=r-(2*b-1)*w(i)/2; d=d+b*w(i);
        end
        if j>0, y(j)=d; end
        m=r+noisy*sig.ef*randn*sig.amp;
        e2=e1; e1=m; v=pole*v+g*(1-pole)*m;
    end
    [~,~,z]=metrics(y,k,osr);
    P=P+z/runs;
end
out=fromPower(P,k,osr); sndr=out(1);
end
function [out,db,z]=metrics(y,k,osr)
% z: power spectrum of the Hann-windowed record
n=numel(y);
z=abs(fft((y-mean(y)).*hann(n))).^2;
z=z(1:n/2+1);
[out,db]=fromPower(z,k,osr);
end
function [noise,h3]=noisePart(z,k,osr)
% in-band noise power outside the harmonics relative to the signal (scaled to the full band), third harmonic in dBc
n=2*(numel(z)-1); top=n/(2*osr);
sig=sum(z(k:k+2));
h=mod((2:10)*k,n); h=min(h,n-h);
bins=setdiff(setdiff(2:top,k-1:k+1),[h-1,h,h+1]);
noise=sum(z(bins+1))*top/numel(bins)/sig;
h3=10*log10(sum(z(3*k:3*k+2))/sig);
end
function [out,db]=fromPower(z,k,osr)
% out = [SNDR, SNR, SFDR] in the signal band from a Hann-windowed power spectrum (or an average of several);
% db: spectrum relative to the signal power
n=2*(numel(z)-1); top=n/(2*osr);
sig=sum(z(k:k+2));
db=10*log10(max(z/sig,1e-17));
band=setdiff(2:top,k-1:k+1);
h=mod((2:10)*k,n); h=min(h,n-h);
noise=setdiff(band,[h-1,h,h+1]);
spur=0;
for b=band, if all(ismember([b-1,b+1],band)), spur=max(spur,sum(z(b:b+2))); end, end
out=[10*log10(sig/(sum(z(band+1))*top/numel(band))),10*log10(sig/(sum(z(noise+1))*top/numel(noise))),10*log10(sig/spur)];
end
