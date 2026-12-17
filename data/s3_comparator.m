% Comparator S3_trim7 with 6-bit trim arrays, TT, 1.1 V, R + C extraction. Run inside data.
lsb=2.2e6/1024;                      % uV, 10-bit LSB of a 2.2 V differential full scale
blue=[.10 .34 .56]; orange=[.86 .35 .13]; gray=[.60 .60 .60];
% 1. Input-referred noise from 256 noisy decisions at each of five inputs.
X=readtable('s3_cmp.csv','TextType','string');
F=X(X.run=="fine",:); N=X(X.run=="noise",:);
assert(~any([F.invalid;N.invalid]))
bounds=[max(F.uV(F.positive==0)),min(F.uV(F.positive==1))];
assert(diff(bounds)>0)
prob=@(a,x) max(1e-12,min(1-1e-12,0.5*erfc((a(1)-x)/(sqrt(2)*exp(a(2))))));
loss=@(a) -sum(N.positive.*log(prob(a,N.uV))+(N.n-N.positive).*log(1-prob(a,N.uV)));
a=fminsearch(loss,[mean(bounds) log(250)]);
sig=exp(a(2));
% 2. Threshold shift of every trim bit, one bit on at a time.
T=readtable('s3_cmp_trim.csv','TextType','string');
mid=@(s) mean([T.last_low_uV(T.name==s),T.first_high_uV(T.name==s)]);
z=mid("zero");
wp=arrayfun(@(j) mid("p"+j)-z,0:5);
wn=arrayfun(@(j) mid("n"+j)-z,0:5);
gap=@(w) max([w(1),w(2:end)-cumsum(w(1:end-1))]);   % largest hole in the subset sums
hole=max(gap(wp),gap(-wn));
% 3. Mismatch Monte Carlo before trimming and 40 samples trimmed one by one.
Mc=readtable('s3_cmp_mc.csv');
C=sortrows(readtable('s3_cmp_cal.csv'),'before_uV');
S=table(["nominal_offset_low";"nominal_offset_high";"noise_rms";"mismatch_sigma_200";"mismatch_max_abs_200"; ...
    "trim_smallest_step";"trim_largest_hole";"trim_range_p_all_on";"trim_range_n_all_on";"trimmed_max_abs_40"], ...
    [bounds(1);bounds(2);sig;std(Mc.offset_uV);max(abs(Mc.offset_uV));min([wp,-wn]);hole;mid("pall")-z;mid("nall")-z;max(abs(C.final_uV))], ...
    'VariableNames',{'quantity','uV'});
S.LSB=S.uV/lsb;
disp(S)
writetable(S,'s3_cmp_metrics.csv')
fig=figure('Visible','off','Color','w','Position',[100 100 1560 520]);
tiledlayout(1,3,'TileSpacing','compact','Padding','compact');
nexttile
x=linspace(-650,750);
plot(x,prob(a,x),'Color',blue,'LineWidth',2)
hold on
scatter(N.uV,N.positive./N.n,46,orange,'filled','MarkerEdgeColor','w')
grid on
ylim([0 1])
xlabel('Differential input (uV)')
ylabel('P(DP > DN), 256 decisions per point')
title({'Input-referred noise',sprintf('RMS %.0f uV = %.3f LSB',sig,sig/lsb)})
legend({'Gaussian fit','Transient-noise simulation'},'Location','northwest','Box','off')
nexttile
b=bar(0:5,[wp;wn]'/1e3,'grouped','EdgeColor','none');
b(1).FaceColor=blue; b(2).FaceColor=orange;
hold on
for j=0:5
    text(j-.15,wp(j+1)/1e3,sprintf('%.2f',wp(j+1)/1e3),'HorizontalAlignment','center','VerticalAlignment','bottom','FontSize',9)
    text(j+.15,wn(j+1)/1e3,sprintf('%.2f',wn(j+1)/1e3),'HorizontalAlignment','center','VerticalAlignment','top','FontSize',9)
end
grid on
ylim([-7.2 7.2])
xlabel('Trim bit switched on')
ylabel('Threshold shift (mV)')
title({'Trim step of each bit',sprintf('smallest %.2f mV = %.2f LSB, range %+.1f / %+.1f mV',min([wp,-wn])/1e3,min([wp,-wn])/lsb,(mid("pall")-z)/1e3,(mid("nall")-z)/1e3)})
legend({'P-side array','N-side array'},'Location','northwest','Box','off')
nexttile
k=(1:height(C))';
patch([0 height(C)+1 height(C)+1 0],[-.1 -.1 .1 .1],[.87 .95 .96],'EdgeColor','none')
hold on
scatter(k,C.before_uV/lsb,34,gray,'filled')
scatter(k,C.final_uV/lsb,34,blue,'filled','MarkerEdgeColor','w')
yline([-.2 .2],'--','Color',[.4 .4 .4])
grid on
xlim([0 height(C)+1])
xlabel('Mismatch sample, sorted by untrimmed offset')
ylabel('Input-referred offset (LSB)')
title({'Mismatch Monte Carlo, trimmed sample by sample',sprintf('untrimmed sigma %.2f LSB (200 runs), trimmed max %.3f LSB',std(Mc.offset_uV)/lsb,max(abs(C.final_uV))/lsb)})
legend({'+/-0.1 LSB target','Untrimmed','Trimmed'},'Location','northwest','Box','off')
sgtitle('StrongARM comparator with 6-bit trim arrays  |  TT, 1.1 V, R + C extraction','FontSize',13)
exportgraphics(fig,'s3_comparator.png','Resolution',170)
close(fig)
