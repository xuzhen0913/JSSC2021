% Stage 4: one conversion of the noise-shaping SAR (S4_ns2, schematic, TT, noise off). Run inside data.
% s4_wave.csv: testbench clocks, differential voltages on the CDAC top plate, at the FIDA input (VX1), at the FIDA
% output and at the comparator input, and the two plates of the reservoir capacitor.
T=readtable('s4_wave.csv'); t=T.time_ns;
phase={[.1 16.6],'sample';[17.0 28.6],'kT/C extraction';[30.9 83.4],'11 decisions';[87.2 98.8],'residue extraction'};
shade=[.93 .96 .97];
fig=figure('Visible','off','Color','w','Position',[100 100 1180 860]);
tl=tiledlayout(fig,4,1,'TileSpacing','tight','Padding','compact');
% clocks
ax=nexttile(tl); hold(ax,'on'); bands(ax,phase,[-.3 9.6],shade,true)
names=["CLKS1","CLKS2","CLKSNC","CLKAMP","CLKNS","CLKEX","CLK"];
for j=1:7
    y=7-j;
    plot(ax,t,y*1.2+T.(names(j))/1.1*.8,'Color',[.16 .30 .46],'LineWidth',1)
end
set(ax,'YTick',(0:6)*1.2+.4,'YTickLabel',flip(names),'XTickLabel',[],'FontSize',10,'TickLength',[0 0]); ylim(ax,[-.3 9.6]); xlim(ax,[0 100]); box(ax,'on')
title(ax,'NS-SAR schematic (S4\_ns2)  |  one 100 ns conversion  |  TT, 1.1 V, noise off','FontSize',12)
% large signals
ax=nexttile(tl); hold(ax,'on'); bands(ax,phase,[-1 1],shade,false)
plot(ax,t,T.top,'Color',[.42 .45 .50],'LineWidth',1.2,'DisplayName','CDAC top plate')
plot(ax,t,T.vx1,'Color',[.16 .47 .84],'LineWidth',1.2,'DisplayName','FIDA input VX1')
ylabel(ax,'Differential (V)'); ylim(ax,[-1 1]); xlim(ax,[0 100]); grid(ax,'on'); set(ax,'XTickLabel',[],'FontSize',10); legend(ax,'Location','northeast','Orientation','horizontal'); box(ax,'on')
% residue
ax=nexttile(tl); hold(ax,'on'); bands(ax,phase,[-40 40],shade,false)
plot(ax,t,T.vx1*1e3,'Color',[.16 .47 .84],'LineWidth',1.2,'DisplayName','FIDA input VX1')
plot(ax,t,T.cmp*1e3,'Color',[.18 .62 .27],'LineWidth',1.2,'DisplayName','comparator input (behind CINT)')
ylabel(ax,'Differential (mV)'); ylim(ax,[-40 40]); xlim(ax,[0 100]); grid(ax,'on'); set(ax,'XTickLabel',[],'FontSize',10); legend(ax,'Location','northeast','Orientation','horizontal'); box(ax,'on')
% FIDA
ax=nexttile(tl); hold(ax,'on'); bands(ax,phase,[-450 1150],shade,false)
plot(ax,t,(T.vsp-T.vsn)*1e3,'Color',[.55 .42 .75],'LineWidth',1.2,'DisplayName','reservoir VSP - VSN')
plot(ax,t,T.amp*1e3,'Color',[.91 .35 .05],'LineWidth',1.2,'DisplayName','FIDA output')
ylabel(ax,'Differential (mV)'); ylim(ax,[-450 1150]); xlim(ax,[0 100]); grid(ax,'on'); set(ax,'FontSize',10); xlabel(ax,'Time in the conversion (ns)'); legend(ax,'Location','east'); box(ax,'on')
exportgraphics(fig,'s4_timing.png','Resolution',170)
close(fig)
function bands(ax,phase,yl,shade,labels)
for j=1:size(phase,1)
    p=phase{j,1};
    patch(ax,[p(1) p(2) p(2) p(1)],[yl(1) yl(1) yl(2) yl(2)],shade,'EdgeColor','none','HandleVisibility','off')
    if labels, text(ax,mean(p),yl(2)-.05*diff(yl),phase{j,2},'HorizontalAlignment','center','VerticalAlignment','top','FontSize',10,'Color',[.25 .3 .35]), end
end
end
