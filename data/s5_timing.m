% Stage 5, step 2: does the noise-shaping loop work in the layout? Run inside data.
% Sixteen conversions with full waveforms on three netlists of S5_core (TT, 1.1 V, noise off, FIDA trim code 6):
% schematic, post-layout C + CC, post-layout R + C + CC.
%   s5_wave_rc / s5_wave_pre    conversion 11 of the R + C + CC run / of the schematic run: testbench clocks, differential voltages
%                               at the CDAC top plate, at the FIDA input (VX1), at the FIDA output and at the comparator input,
%                               and the two plates of the reservoir capacitor (ns, V)
%   s5_cycles_<net>             per conversion (mV): VX1 and FIDA output at the end of the first firing, residue at VX1 after the
%                               last decision, FIDA output at the end of the second firing, residue and common mode at the
%                               comparator, common mode of the FIDA output
%   s5_cycles_rc_v1             the same table for the first version of the layout (capacitor values of stage 4, R + C + CC)
W=readtable('s5_wave_rc.csv'); P=readtable('s5_wave_pre.csv'); t=W.time_ns;
C=struct('pre',readtable('s5_cycles_pre.csv'),'c',readtable('s5_cycles_c.csv'),'rc',readtable('s5_cycles_rc.csv'),'v1',readtable('s5_cycles_rc_v1.csv'));
phase={[.1 16.6],'sample';[17.0 28.6],'kT/C extraction';[30.9 83.4],'11 decisions';[87.2 98.8],'residue extraction'};
shade=[.93 .96 .97]; blue=[.16 .47 .84]; grey=[.55 .58 .62]; green=[.18 .62 .27]; orange=[.91 .35 .05];
fig=figure('Visible','off','Color','w','Position',[100 100 1180 900]);
tl=tiledlayout(fig,4,1,'TileSpacing','compact','Padding','loose');
% one conversion: large signals
ax=nexttile(tl); hold(ax,'on'); bands(ax,phase,[-1 1],shade,true)
plot(ax,t,W.top,'Color',grey,'LineWidth',1.2,'DisplayName','CDAC top plate')
plot(ax,t,W.vx1,'Color',blue,'LineWidth',1.2,'DisplayName','FIDA input VX1')
ylabel(ax,'Differential (V)'); ylim(ax,[-1 1]); xlim(ax,[0 100]); grid(ax,'on'); set(ax,'XTickLabel',[],'FontSize',10); legend(ax,'Location','southeast','Orientation','horizontal'); box(ax,'on')
title(tl,'S5\_core layout, R + C + CC  |  one 100 ns conversion and the residue of 16 conversions  |  TT, 1.1 V, noise off','FontSize',11)
% one conversion: residue
ax=nexttile(tl); hold(ax,'on'); bands(ax,phase,[-40 40],shade,false)
plot(ax,t,W.vx1*1e3,'Color',blue,'LineWidth',1.2,'DisplayName','FIDA input VX1')
plot(ax,t,W.cmp*1e3,'Color',green,'LineWidth',1.2,'DisplayName','comparator input (behind CINT)')
ylabel(ax,'Differential (mV)'); ylim(ax,[-40 40]); xlim(ax,[0 100]); grid(ax,'on'); set(ax,'XTickLabel',[],'FontSize',10); legend(ax,'Location','northeast','Orientation','horizontal'); box(ax,'on')
% one conversion: FIDA, layout against schematic
ax=nexttile(tl); hold(ax,'on'); bands(ax,phase,[-450 1150],shade,false)
plot(ax,t,(W.vsp-W.vsn)*1e3,'Color',[.55 .42 .75],'LineWidth',1.2,'DisplayName','reservoir VSP - VSN')
plot(ax,t,W.amp*1e3,'Color',orange,'LineWidth',1.2,'DisplayName','FIDA output')
plot(ax,P.time_ns,P.amp*1e3,':','Color',grey,'LineWidth',1.2,'DisplayName','FIDA output, schematic')
ylabel(ax,'Differential (mV)'); ylim(ax,[-450 1150]); xlim(ax,[0 100]); grid(ax,'on'); set(ax,'FontSize',10); xlabel(ax,'Time in the conversion (ns)'); legend(ax,'Location','east'); box(ax,'on')
% residue after the last decision, conversion by conversion
ax=nexttile(tl); hold(ax,'on')
plot(ax,C.v1.conversion,C.v1.residue_mV,'-s','Color',[.85 .60 .60],'LineWidth',1,'MarkerSize',5,'DisplayName','first layout, R + C + CC (capacitor values of stage 4)')
plot(ax,C.pre.conversion,C.pre.residue_mV,':o','Color',grey,'LineWidth',1.2,'MarkerSize',5,'DisplayName','schematic')
plot(ax,C.c.conversion,C.c.residue_mV,'-o','Color',green,'LineWidth',1.2,'MarkerSize',5,'DisplayName','final layout, C + CC')
plot(ax,C.rc.conversion,C.rc.residue_mV,'-o','Color',blue,'LineWidth',1.4,'MarkerSize',5,'MarkerFaceColor',blue,'DisplayName','final layout, R + C + CC')
yline(ax,0,'Color',[.3 .3 .3],'HandleVisibility','off')
ylabel(ax,'Residue at VX1 (mV)'); xlabel(ax,'Conversion'); xlim(ax,[-.5 15.5]); ylim(ax,[-5 7]); grid(ax,'on'); set(ax,'FontSize',10,'XTick',0:15); box(ax,'on')
legend(ax,'Location','northwest','NumColumns',2)
exportgraphics(fig,'s5_timing.png','Resolution',170)
close(fig)
% table: gain of the two firings and size of the residue
names=["schematic","final layout, C + CC","final layout, R + C + CC","first layout, R + C + CC"]; keys=["pre","c","rc","v1"]; rows={};
for j=1:4
    T=C.(keys(j));
    g1=T.vx1_fire1_mV\T.amp_fire1_mV; g2=T.residue_mV\T.amp_fire2_mV;
    rows(end+1,:)={char(names(j)),g1,g2,rms(T.residue_mV),max(abs(T.residue_mV)),mean(T.amp_cm_mV)};
end
T=cell2table(rows,'VariableNames',{'netlist','fida_gain_first_firing','fida_gain_second_firing','residue_rms_mV','residue_max_mV','fida_output_common_mode_mV'});
disp(T)
writetable(T,'s5_timing.csv')
function bands(ax,phase,yl,shade,labels)
for j=1:size(phase,1)
    p=phase{j,1};
    patch(ax,[p(1) p(2) p(2) p(1)],[yl(1) yl(1) yl(2) yl(2)],shade,'EdgeColor','none','HandleVisibility','off')
    if labels, text(ax,mean(p),yl(2)-.05*diff(yl),phase{j,2},'HorizontalAlignment','center','VerticalAlignment','top','FontSize',10,'Color',[.25 .3 .35]), end
end
end
