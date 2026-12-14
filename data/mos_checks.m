A=readtable('mos_cmp.csv'); L=readtable('mos_logic.csv');
assert(all(L.target==L.code & L.code+L.negative==1023));
f=figure('Visible','off','Position',[0 0 1150 740],'Color','white');
tiledlayout(2,2);
for sign=[-1 1]
 for edge=[1 5]
  nexttile; t=mod(A.time_ns,7); I=abs(t-edge)<0.5 & sign*A.diff_uV>0;
  plot((t(I)-edge)*1e3,[A.clk(I),A.dp(I),A.dn(I)],'LineWidth',1.5); grid on;
  xlabel('Time from clock edge start (ps)'); ylabel('V'); legend('CLK','DP','DN','Location','best');
  title(sprintf('Differential input %+d uV',10*sign));
 end
end
exportgraphics(f,'mos_comparator.png','Resolution',160); close(f);
