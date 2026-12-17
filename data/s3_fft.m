% TT post-layout bit streams of the SAR core (and the pre-layout ones as a reference). Run inside data.
% The streams were simulated on S3_core10; S3_core11 is the same circuit and layout with the final port list.
% Every file holds the 11 output bits D10..D0 of the core (D10 = first decision = MSB, D10 = 1 for VINP > VINN).
% The analogue value is rebuilt from these 11 bits alone.
% s3_cal / s3_eval / s3_eval_noise*  netlist with parasitic capacitance and coupling capacitance (C + CC): the
%                                    standard for performance numbers; it is fast, so the noisy sequence is
%                                    repeated with several sets of noise seeds
% s3_rc_cal / s3_rc_eval / s3_rc_eval_noise  the same sequences on the netlist that also has the parasitic
%                                    resistance (R + C + CC), kept as a cross-check
% Digital weight calibration, not machine learning: the offset and the 11 bit
% weights are solved by least squares from one post-layout run (calibration
% sequence) and applied unchanged to a second, independent post-layout run
% (evaluation sequence) that is the only one used for the FFT and the metrics.
fs=10e6; osr=8;
cal=loadBits('s3_cal.csv',128,3,1.075,37);
ev=loadBits('s3_eval.csv',256,13,1.07,11);
beta=weights(cal,ev);
writetable(table(["offset";"D"+string((10:-1:0)')],beta), 's3_weights.csv')
rows=["binary_in_band";"calibrated_in_band";"calibrated_Nyquist"];
[M,db,after,wide]=report(ev,beta,osr);
names=cellstr("noise_off_"+rows); quiet=after; noise="off";
if isfile('s3_eval_noise.csv')
    % Same evaluation sequence simulated with Spectre transient noise, so it
    % contains comparator and kT/C noise on top of the layout offset. The
    % weights still come from the noise-free calibration sequence. This is the
    % stream that is plotted.
    evn=loadBits('s3_eval_noise.csv',256,13,1.07,11);
    [Mn,db,after,wide]=report(evn,beta,osr);
    M=[Mn;M]; names=[cellstr("noise_on_"+rows);names]; noise="on";
    % further sets of noise seeds: one in-band row each, then all sets together (noise powers averaged)
    sets=Mn(2,:);
    for j=1:9
        file=sprintf('s3_eval_noise%d.csv',j);
        if ~isfile(file), break, end
        Mj=report(loadBits(file,256,13,1.07,11),beta,osr);
        sets=[sets;Mj(2,:)]; M=[M;Mj(2,:)]; names=[names;{sprintf('noise_on_set%d_calibrated_in_band',j)}];
    end
    if size(sets,1)>1
        pw=@(c) -10*log10(mean(10.^(-sets(:,c)/10)));
        M=[M;pw(1),(pw(1)-1.76)/6.02,pw(3),min(sets(:,4))]; names=[names;{'noise_on_all_sets_calibrated_in_band'}];
    end
end
rc=[];
if exist('sets','var') && size(sets,1)>1, allsets=M(end,:); else, allsets=[]; end
if isfile('s3_rc_cal.csv')
    % cross-check on the R + C + CC netlist, with its own weights
    rcal=loadBits('s3_rc_cal.csv',128,3,1.075,37);
    rev=loadBits('s3_rc_eval.csv',256,13,1.07,11);
    rbeta=weights(rcal,rev);
    Mr=report(rev,rbeta,osr); Mrn=report(loadBits('s3_rc_eval_noise.csv',256,13,1.07,11),rbeta,osr);
    M=[M;Mrn;Mr]; names=[names;cellstr("rc_noise_on_"+rows);cellstr("rc_noise_off_"+rows)]; rc=[Mrn(2,:);Mr(2,:)];
end
if isfile('s3_pre_cal.csv')
    % Schematic netlist before layout: the same two sequences, with its own weights.
    pc=loadBits('s3_pre_cal.csv',128,3,1.075,37);
    pe=loadBits('s3_pre_eval.csv',256,13,1.07,11);
    M=[M;report(pe,weights(pc,pe),osr)]; names=[names;cellstr("pre_layout_"+rows)];
end
T=array2table(M,'VariableNames',{'SNDR_dB','ENOB_bits','SNR_dB','SFDR_dBc'},'RowNames',names);
disp(T)
writetable(T,'s3_metrics.csv','WriteRowNames',true)
fig=figure('Visible','off','Color','w','Position',[100 100 1120 620]);
f=(0:128)*fs/256/1e6;
hold on
patch([0 .625 .625 0],[-115 -115 5 5],[.87 .95 .96],'EdgeColor','none')
stem(f(2:end),db(2:end),'Marker','none','Color',[.1 .34 .56],'BaseValue',-115)
plot(f(14),0,'o','MarkerFaceColor',[.86 .35 .13],'MarkerEdgeColor','none')
xline(.625,'--','625 kHz','LabelVerticalAlignment','bottom')
xlim([0 5])
ylim([-115 5])
grid on
set(gca,'FontSize',12)
xlabel('Frequency (MHz)')
ylabel('Power per bin (dBc)')
title('Bridge SAR ADC post-layout  |  Digitally calibrated output  |  TT, 1.1 V, C + CC extraction')
subtitle(sprintf('10 MS/s   ·   OSR 8   ·   507.8125 kHz input   ·   256 samples   ·   transient noise %s',noise))
label=sprintf(['0–625 kHz   |   ENOB %.3f bits\nSNDR %.2f dB     SNR %.2f dB     SFDR %.2f dBc\n' ...
    'Nyquist   |   ENOB %.3f bits     SNDR %.2f dB'],after(2),after(1),after(3),after(4),wide(2),wide(1));
if noise=="on"
    label=sprintf('%s\nTransient noise off, 0–625 kHz   |   ENOB %.3f bits     SNDR %.2f dB',label,quiet(2),quiet(1));
end
if ~isempty(allsets)
    label=sprintf('%s\n%d sets of noise seeds combined, 0–625 kHz   |   ENOB %.3f bits     SNDR %.2f dB',label,size(sets,1),allsets(2),allsets(1));
end
if ~isempty(rc)
    label=sprintf('%s\nR + C + CC netlist, 0–625 kHz   |   ENOB %.3f bits     noise off %.3f bits',label,rc(1,2),rc(2,2));
end
text(1.3,-7,label,'VerticalAlignment','top','FontSize',12,'BackgroundColor','white','Margin',10)
exportgraphics(fig,'s3_fft.png','Resolution',180)
close(fig)
function beta=weights(cal,ev)
% Estimate sampling phase from the calibration tone. Jointly fit the quadrature
% term and all bit coefficients with the in-phase coefficient fixed.
theta=2*pi*3*(0:127)'/128 + deg2rad(37);
A=[ones(128,1),cal,-cos(theta)];
% Columns 7 and 8 are D4 and D3. With D3 = 1-D4 only the offset and weight difference are identifiable.
keep=true(1,13);
if all(cal(:,7)+cal(:,8)==1)
    assert(all(ev(:,7)+ev(:,8)==1),'Complement constraint failed on evaluation stream')
    keep(9)=false; % absorb D3 in offset and D4, force coefficient of D3 to zero
end
assert(rank(A(:,keep))==nnz(keep))
p=zeros(13,1);
p(keep)=A(:,keep)\sin(theta);
beta=p(1:12)*1.075/hypot(1,p(13));
end
function [M,db,after,wide]=report(bits,beta,osr)
y=[ones(size(bits,1),1),bits]*beta;
raw=bits*2.^(10:-1:0)';
[before,~]=metrics(raw,13,osr);
[after,db]=metrics(y,13,osr);
[wide,~]=metrics(y,13,1);
M=[before;after;wide];
end
function bits=loadBits(path,n,k,amp,phase)
% bits(:,1) = D10 (MSB) ... bits(:,11) = D0
T=readtable(path);
assert(isequal(string(T.Properties.VariableNames),["sample","vin99","D"+string(10:-1:0)]))
assert(height(T)==n && isequal(T.sample,(0:n-1)'))
assert(max(abs(T.vin99-amp*sin(2*pi*k*(T.sample+.99)/n+deg2rad(phase))))<1e-5)
bits=T{:,3:13};
assert(all(bits==0 | bits==1,'all'))
end
function [out,db]=metrics(y,k,osr)
n=numel(y);
z=abs(fft(y-mean(y))).^2;
z=z(1:n/2+1); z(end)=z(end)/2;
db=10*log10(max(z/z(k+1),1e-15));
band=setdiff(1:n/(2*osr),k);
h=mod((2:10)*k,n);
noise=setdiff(band,min(h,n-h));
sndr=10*log10(z(k+1)/sum(z(band+1)));
out=[sndr,(sndr-1.76)/6.02,10*log10(z(k+1)/sum(z(noise+1))),-max(db(band+1))];
end
