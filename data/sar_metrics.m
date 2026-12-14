function sar_metrics(tag)
T=readtable([tag '.csv']);
x=T.code; N=numel(x); fs=10e6; k=31; if strcmp(tag,'tone7'), k=7; end
assert(N==512 && all(T.negative+x==1023) && all(T.sample==(0:N-1)'));
P=abs(fft(x-mean(x))/N).^2;
P=P(1:N/2+1); P(2:end-1)=2*P(2:end-1);
sig=P(k+1); noise=P; noise([1 k+1])=0;
sndr=10*log10(sig/sum(noise)); sfdr=10*log10(sig/max(noise));
h=mod(k*(2:10),N); h=min(h,N-h); noise(h+1)=0;
snr=10*log10(sig/sum(noise)); enob=(sndr-1.76)/6.02;
metrics=table(N,fs,k,snr,sndr,sfdr,enob);
disp(metrics); writetable(metrics,[tag '_metrics.csv']);
f=figure('Visible','off','Position',[0 0 1150 750],'Color','white');
tiledlayout(2,1);
vin=T.vin; if ismember('sampleVin',T.Properties.VariableNames), vin=T.sampleVin; end
nexttile; stairs(T.sample(1:80)*1e6/fs,x(1:80),'LineWidth',1.3);
hold on; plot(T.sample(1:80)*1e6/fs,512+vin(1:80)*512/1.1,'--');
ylabel('Code'); xlabel('Time (us)'); grid on; legend('SAR','Input scaled to codes');
title(sprintf('%s   |   %.4f kHz   |   10 MS/s',strrep(tag,'_',' '),k*fs/N/1e3));
nexttile; plot((0:N/2)*fs/N/1e6,10*log10(max(P/sig,1e-15))); ylim([-120 5]); grid on;
xlabel('Frequency (MHz)'); ylabel('Power (dBc)');
title(sprintf('SNR %.3f dB   SNDR %.3f dB   ENOB %.4f bit',snr,sndr,enob));
exportgraphics(f,[tag '.png'],'Resolution',160); close(f);
end
