% Stage 5: the complete converter S5_core in layout (SAR core + noise-shaping loop), post-layout netlist with C + CC, TT 1.1 V.
% Run inside data. Every stream holds the 11 output bits D10..D0 (D10 = first decision = MSB); the analogue value is
% rebuilt from these bits alone. res_uV / cmp_uV are simulator probes at VX1 and at the comparator input after the
% last decision; they are only used to measure the loop coefficients.
%   s5_ns_cal[_cons]              calibration sequence: 1024 points, 107.4 kHz, noise off
%   s5_ns_cal_noise<j>[_cons]     calibration sequence with transient noise, starting phase 37 + 90 (j - 1) deg
%   s5_ns_eval                evaluation sequence: 1024 points, 126.95 kHz, noise off
%   s5_ns_eval_noise<j>       the same with transient noise, one file per set of noise seeds
%   s5_ns_final[_noise<j>]_cons   final evaluation sequence: 4096 points, 129.39 kHz, errpreset = conservative
% Files without _cons are simulated with errpreset = moderate; of these only s5_ns_eval_noise1 and s5_ns_cal_noise1 exist.
% The weights must come from calibration sequences of the same accuracy as the record: moderate weights on the
% conservative record leave a third harmonic at -84 dBc (-91 dBc with conservative weights).
% Digital weight calibration, not machine learning: offset and bit weights are solved by least squares in the signal band
% from the calibration sequences and applied unchanged to the evaluation sequences. Sequences without noise use the weights
% of the noise-free calibration sequence, those with noise the weights of the noisy calibration sequences (one fit).
% Fit and spectra use a Hann window: the tone occupies three bins, bins 0 and 1 belong to the offset, and the noise found
% in the remaining in-band bins is scaled up to the full 625 kHz.
% Records simulated in pieces: the loop keeps its last two errors, so a piece that starts from its own warm-up does not
% continue the piece in front of it, and pieces joined directly leave an unshaped error at every joint (a 256-point record
% without noise drops from 100.7 dB to 81.3 dB in 4 pieces). Every piece therefore also brings the last 16 conversions of
% its warm-up, which repeat the end of the piece in front of it, and the two are blended over these samples with
% raised-cosine weights (98.1 dB for the same record). Where two pieces are averaged their noise power is reduced; the
% factor is known (Hann-weighted mean of the sum of the squared weights) and the noise is divided by it.
fs=10e6; osr=8; amp=1.07;
[beta,betaN]=calibrate('',osr);            % from the sequences simulated with errpreset = moderate
[betaC,betaNC]=calibrate('_cons',osr);     % from the conservative ones, for the final sequence
writetable(table(["offset";"D"+string((10:-1:0)')],beta,betaN,betaC,betaNC,'VariableNames', ...
    {'term','weight_V','weight_noisy_calibration_V','weight_conservative_V','weight_noisy_calibration_conservative_V'}),'s5_ns_weights.csv')
recs=struct('file',{'s5_ns_eval','s5_ns_final','s5_ns_final'},'tail',{'','_cons','_cons'},'n',{1024,4096,4096},'k',{13,53,53}, ...
    'label',{"evaluation sequence, 1024 points","final evaluation sequence, 4096 points, conservative","final"}, ...
    'beta',{beta,betaC,betaC},'betaN',{betaN,betaNC,betaNC});
rows={}; spec=struct('n',{},'k',{},'quiet',{},'noise',{},'q',{},'s',{},'sets',{});
for r=1:2
    n=recs(r).n; k=recs(r).k; S=struct('n',n,'k',k,'quiet',[],'noise',[],'q',NaN(1,3),'s',NaN(1,3),'sets',0);
    file=[recs(r).file recs(r).tail '.csv'];
    if isfile(file) && ~any(isnan(recs(r).beta))
        [bits,g,raw]=loadBits(file,n);
        [S.q,S.quiet]=metrics([ones(n,1),bits]*recs(r).beta,k,osr,g);
        L=loopfit(raw,n,k);
        rows(end+1,:)={char(recs(r).label),n,k*fs/n/1e3,"off",0,S.q(1),S.q(2),S.q(3),(S.q(1)-1.76)/6.02,max(raw.piece)+1,-10*log10(g),L.k,L.a(1),L.a(2),L.a3,L.pole,L.g,L.lsb*1e3,L.rms*1e6};
    end
    P=[]; j=1;
    while isfile(sprintf('%s_noise%d%s.csv',recs(r).file,j,recs(r).tail))
        [b,g,raw]=loadBits(sprintf('%s_noise%d%s.csv',recs(r).file,j,recs(r).tail),n);
        [o,~,z]=metrics([ones(n,1),b]*recs(r).betaN,k,osr,g); P=[P,z]; j=j+1;
        fprintf('%s noise set %d: SNDR %.2f dB, SNR %.2f dB, SFDR %.2f dB\n',recs(r).file,j-1,o);
    end
    if ~isempty(P)
        S.sets=size(P,2);
        [S.s,S.noise]=fromPower(mean(P,2),k,osr);
        rows(end+1,:)={char(recs(r).label),n,k*fs/n/1e3,"on",S.sets,S.s(1),S.s(2),S.s(3),(S.s(1)-1.76)/6.02,max(raw.piece)+1,-10*log10(g),NaN,NaN,NaN,NaN,NaN,NaN,NaN,NaN};
    end
    spec(r)=S;
end
T=cell2table(rows,'VariableNames',{'sequence','points','input_kHz','transient_noise','noise_seed_sets','SNDR_dB','SNR_dB','SFDR_dBc','ENOB_bits', ...
    'pieces','noise_correction_for_the_blend_dB','signal_gain_to_VX1','a1','a2','a3','ciff_pole','ciff_gain','lsb_step_referred_to_the_input_mV','loop_fit_rms_uV'});
disp(T)
writetable(T,'s5_ns_metrics.csv')
% --- figure: spectrum of the longest record that exists ---
r=find(arrayfun(@(s) ~isempty(s.noise) || ~isempty(s.quiet),spec),1,'last');
S=spec(r); n=S.n; f=(1:n/2)*fs/n/1e6;
fig=figure('Visible','off','Color','w','Position',[100 100 980 560]);
ax=axes(fig); hold(ax,'on')
patch(ax,[f(1)/1.2 .625 .625 f(1)/1.2],[-150 -150 5 5],[.93 .96 .97],'EdgeColor','none','HandleVisibility','off')
if ~isempty(S.quiet)
    plot(ax,f,S.quiet(2:end),'-','Color',[.62 .66 .70],'LineWidth',.8,'DisplayName',sprintf('transient noise off   SNDR %.1f dB',S.q(1)))
end
if ~isempty(S.noise)
    plot(ax,f,S.noise(2:end),'-','Color',[.16 .47 .84],'LineWidth',.9, ...
        'DisplayName',sprintf('transient noise on   SNDR %.1f dB, ENOB %.2f bit, SNR %.1f dB, SFDR %.1f dBc',S.s(1),(S.s(1)-1.76)/6.02,S.s(2),S.s(3)))
end
xline(ax,.625,'--','625 kHz','LabelVerticalAlignment','bottom','HandleVisibility','off')
set(ax,'XScale','log','FontSize',11); grid(ax,'on'); ax.XMinorGrid='off';
xlim(ax,[f(1)/1.2 5]); ylim(ax,[-150 5])
xlabel(ax,'Frequency (MHz)'); ylabel(ax,'Power per bin, Hann window (dBc)')
legend(ax,'Location','northwest')
title(ax,sprintf('S5\\_core, post-layout C + CC, TT 1.1 V  |  10 MS/s, OSR 8, %.2f kHz input, %d samples',S.k*fs/n/1e3,n),'FontSize',11,'FontWeight','normal')
exportgraphics(fig,'s5_ns_fft.png','Resolution',170)
close(fig)

function [beta,betaN]=calibrate(tail,osr)
% weights from the noise-free calibration sequence and from the noisy ones (NaN where there is no file)
beta=NaN(12,1); betaN=NaN(12,1);
if isfile(['s5_ns_cal' tail '.csv']), beta=weights({loadBits(['s5_ns_cal' tail '.csv'],1024)},11,1.075,37,osr); end
cals={}; j=1;
while isfile(sprintf('s5_ns_cal_noise%d%s.csv',j,tail)), cals{j}=loadBits(sprintf('s5_ns_cal_noise%d%s.csv',j,tail),1024); j=j+1; end
if ~isempty(cals), betaN=weights(cals,11,1.075,37+90*(0:numel(cals)-1),osr); end
end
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
function [bits,gain,raw]=loadBits(path,n)
% bits(:,1) = D10 (MSB) ... bits(:,11) = D0. A record simulated in pieces has the columns piece, lead (1: conversion of
% the warm-up) and fade (weight of the row; the weights of one sample add up to 1). The blend is linear, so it is applied
% to the bit columns. gain: noise power of the blended record relative to a record in one piece.
% raw: the rows as simulated; res = residue at VX1, cmp = residue at the comparator input
T=readtable(path);
v=string(T.Properties.VariableNames);
assert(isequal(v(1:15),["sample","vin85","D"+string(10:-1:0),"res_uV","cmp_uV"]))
raw=struct('sample',T.sample,'bits',T{:,3:13},'res',T.res_uV*1e-6,'cmp',T.cmp_uV*1e-6,'piece',zeros(height(T),1));
assert(all(raw.bits==0 | raw.bits==1,'all'))
if numel(v)==15
    assert(height(T)==n && isequal(T.sample,(0:n-1)'))
    bits=raw.bits; gain=1;
else
    assert(isequal(v(16:18),["piece","lead","fade"]))
    raw.piece=T.piece;
    assert(max(abs(accumarray(T.sample+1,T.fade,[n 1])-1))<1e-5)
    bits=zeros(n,11);
    for i=1:11, bits(:,i)=accumarray(T.sample+1,T.fade.*raw.bits(:,i),[n 1]); end
    h2=hann(n).^2;
    gain=sum(h2.*accumarray(T.sample+1,T.fade.^2,[n 1]))/sum(h2);
end
end
function L=loopfit(raw,n,k)
% Residue at VX1: e[n] = k_s vin - sum w_i b_i[n] + a1 e[n-1] - a2 e[n-2] + a3 e[n-3] + offset (least squares; the tone
% enters as sine and cosine, and the two CFIR2 capacitors that take turns add an offset that alternates). a3 is not a
% designed path: in the layout a small part of the error survives one more conversion, and without this term a1 and a2
% come out biased. The comparator sees
% e + v, v = voltage across CINT; the parasitic at the comparator input divides: v = s - lam e with the state
% s[n] = pole s[n-1] + c e[n-1] + leak[n] (see s4_ns.m). Rows whose three predecessors belong to the same piece.
e=raw.res; c=raw.cmp; t=2*pi*k*raw.sample/n;
j=find(raw.piece(4:end)==raw.piece(1:end-3))+3;
A=[sin(t(j)),cos(t(j)),-raw.bits(j,:),ones(numel(j),1),e(j-1),-e(j-2),(-1).^raw.sample(j),e(j-3)];
p=A\e(j);
L.k=hypot(p(1),p(2))/1.07; L.a=[p(15),p(16)]; L.a3=p(18); L.lsb=p(13)/L.k; L.rms=std(e(j)-A*p);
v=c-e;
q=[v(j-1),e(j-1),e(j),A(:,1:14)]\v(j);
L.lam=-q(3); L.pole=q(1);
L.g=(q(2)-L.pole*L.lam)/((1-L.pole)*(1-L.lam));
end
function [out,db,z]=metrics(y,k,osr,gain)
% z: power spectrum of the Hann-windowed record; outside the three signal bins it is divided by gain (see loadBits)
n=numel(y);
z=abs(fft((y-mean(y)).*hann(n))).^2;
z=z(1:n/2+1);
z([1:k-1,k+3:end])=z([1:k-1,k+3:end])/gain;
[out,db]=fromPower(z,k,osr);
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
