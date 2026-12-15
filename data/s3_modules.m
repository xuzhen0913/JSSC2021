% Per-module figures of the post-layout core S3_core7. Run inside data.
%   s3_cdac_map.png    unit-capacitor assignment of one CDAC array (s3_cdac_map.csv)
%   s3_conversion.png  one post-layout conversion: top plates, comparator outputs, bit latches (s3_wave.csv)
%   s3_logic_metrics.csv  comparator decision delay and latch delay of the 11 decisions
blue=[37 125 224]/255; orange=[244 114 48]/255; aqua=[0 184 148]/255;
ink=[.1 .1 .1]; soft=[.4 .4 .4]; grid=[.9 .9 .9];

%% CDAC unit assignment
opts=detectImportOptions('s3_cdac_map.csv','Delimiter',',');
opts=setvartype(opts,{'kind','label'},'string');
M=readtable('s3_cdac_map.csv',opts);
M.label(ismissing(M.label))="";
kinds=["S","M","L","B","C","D"];
names=["input sampling group, 65 units","DAC MSB segment 32..1, 63 units","DAC LSB segment 16..2, 30 units", ...
    "bridge, 2 units","tied to Vcm, 2 units","grounded dummy, 72 units"];
face=[blue;orange;aqua;1 1 1;1 1 1;.89 .89 .89];
assert(isequal([sum(M.kind=="S") sum(M.kind=="M") sum(M.kind=="L") sum(M.kind=="B") sum(M.kind=="C") sum(M.kind=="D")],[65 63 30 2 2 72]))
fig=figure('Visible','off','Color','w','Position',[100 100 980 900]);
ax=axes(fig,'Position',[.07 .07 .62 .86]); hold(ax,'on')
h=gobjects(1,6);
for k=1:6
    T=M(M.kind==kinds(k),:);
    for j=1:height(T)
        edge='w'; if any(kinds(k)==["B","C"]), edge=soft; end
        h(k)=rectangle(ax,'Position',[T.col(j)+.04 T.row(j)+.04 .92 .92],'FaceColor',face(k,:),'EdgeColor',edge,'LineWidth',.75);
        text(ax,T.col(j)+.5,T.row(j)+.5,char(T.label(j)),'HorizontalAlignment','center','FontSize',10,'Color',ink)
    end
end
axis(ax,'equal'); xlim(ax,[0 13]); ylim(ax,[0 18]); ax.Box='off'; ax.TickLength=[0 0];
ax.XTick=.5:1:12.5; ax.XTickLabel=0:12; ax.YTick=.5:1:17.5; ax.YTickLabel=0:17; ax.FontSize=10;
ax.XColor=soft; ax.YColor=soft;
xlabel(ax,'column  (0 = next to the logic, 12 = outer edge)','Color',ink)
ylabel(ax,'row  (0 = bottom)','Color',ink)
title(ax,'CDAC array, one side: 13 x 18 identical 6.16 fF unit capacitors','FontSize',12,'FontWeight','normal','Color',ink)
lg=axes(fig,'Position',[.71 .07 .28 .86],'Visible','off'); xlim(lg,[0 1]); ylim(lg,[0 1]); hold(lg,'on')
for k=1:6
    y=.78-.07*(k-1);
    edge='w'; if any(kinds(k)==["B","C"]), edge=soft; end
    rectangle(lg,'Position',[.02 y-.02 .07 .04],'FaceColor',face(k,:),'EdgeColor',edge,'LineWidth',.75);
    text(lg,.12,y,names(k),'FontSize',10,'Color',ink,'VerticalAlignment','middle')
end
text(lg,.02,.86,{'S = bottom plate takes the input','number = units in that DAC group'},'FontSize',10,'Color',soft)
text(lg,.02,.34,{'162 active + 72 dummy = 234 units','Dummies fill the blanks and form','the outer ring; both plates grounded.'},'FontSize',10,'Color',soft,'VerticalAlignment','top')
exportgraphics(fig,'s3_cdac_map.png','Resolution',170)
close(fig)

%% one conversion
W=readtable('s3_wave.csv');
t=W.time_ns;
cr=@(y,t0,up) firstCross(t,y,t0,up);
rows=strings(0,1); val=zeros(0,1);
dcmp=zeros(11,1); dlat=zeros(11,1); code=zeros(11,1);
for i=0:10
    tc=cr(W.clk,127+6.5*i,true);
    td=min([cr(W.dp,tc,true),cr(W.dn,tc,true)]);
    te=tc+2.5;                                   % testbench latch enable w_i rises 2.5 ns after clk
    tl=min([cr(W.("a"+i),tc,true),cr(W.("b"+i),tc,true)]);
    dcmp(i+1)=(td-tc)*1e3; dlat(i+1)=(tl-te)*1e3;
    code(i+1)=W.("a"+i)(end)>.55;
end
Tm=table((0:10)',code,round(dcmp),round(dlat),'VariableNames',{'decision','a_bit','comparator_delay_ps','latch_delay_ps'});
writetable(Tm,'s3_logic_metrics.csv')
disp(Tm)
fprintf('comparator delay %d..%d ps, latch delay %d..%d ps\n',round(min(dcmp)),round(max(dcmp)),round(min(dlat)),round(max(dlat)))

fig=figure('Visible','off','Color','w','Position',[100 100 1120 820]);
tl=tiledlayout(fig,7,1,'TileSpacing','compact','Padding','compact');
x0=100; x1=200;
% top plates
ax1=nexttile(tl,1,[3 1]); hold(ax1,'on')
patch(ax1,[100.1 124.1 124.1 100.1],[.38 .38 .72 .72],[.94 .94 .94],'EdgeColor','none')
text(ax1,112,.705,'sample','HorizontalAlignment','center','Color',soft,'FontSize',10)
text(ax1,162,.705,'11 decisions, 6.5 ns each','HorizontalAlignment','center','Color',soft,'FontSize',10)
plot(ax1,t,W.ip,'Color',blue,'LineWidth',1.5)
plot(ax1,t,W.im,'Color',orange,'LineWidth',1.5)
text(ax1,125.3,.705,'ip','Color',ink,'FontSize',10); text(ax1,125.3,.405,'im','Color',ink,'FontSize',10)
ylim(ax1,[.38 .72]); ylabel(ax1,'top plates (V)')
title(ax1,'One post-layout conversion of S3_core7  |  TT, 1.1 V, capacitive PEX  |  sample 1 of the evaluation sequence','FontSize',12,'FontWeight','normal','Color',ink,'Interpreter','none')
% comparator outputs
ax2=nexttile(tl,4,[1 1]); hold(ax2,'on')
plot(ax2,t,W.dp,'Color',blue,'LineWidth',1.2)
plot(ax2,t,W.dn,'Color',orange,'LineWidth',1.2)
ylim(ax2,[-.1 1.55]); ax2.YTick=[0 1.1]; ylabel(ax2,'cmp out (V)')
text(ax2,129.6,1.33,'dp','Color',ink,'FontSize',10,'HorizontalAlignment','center'); text(ax2,142.6,1.33,'dn','Color',ink,'FontSize',10,'HorizontalAlignment','center')
% bit latches as a raster, a0 on top
ax3=nexttile(tl,5,[3 1]); hold(ax3,'on')
for i=0:10
    y=10-i;
    plot(ax3,t,y+.7*W.("a"+i)/1.1,'Color',blue,'LineWidth',1.1)
    plot(ax3,t,y+.7*W.("b"+i)/1.1,'Color',orange,'LineWidth',1.1)
    text(ax3,x1+.6,y+.3,sprintf('%d',code(i+1)),'FontSize',9,'Color',ink)
end
ylim(ax3,[-.2 11.9]); ax3.YTick=(0:10)+.3; ax3.YTickLabel="a"+string(10:-1:0);
ylabel(ax3,'bit latches'); xlabel(ax3,'time (ns)')
text(ax3,101,11.4,'a (blue) and its complement b (orange) for each decision; the latched value of a is printed at the right','Color',soft,'FontSize',10,'Interpreter','none')
for ax=[ax1 ax2 ax3]
    xlim(ax,[x0 x1]); ax.Box='off'; ax.FontSize=10; ax.XColor=soft; ax.YColor=soft; ax.GridColor=grid; ax.GridAlpha=1;
    ax.XGrid='on'; ax.TickDir='out'; ax.Layer='bottom'; ax.YLabel.Color=ink; ax.XLabel.Color=ink;
end
ax1.XTickLabel=[]; ax2.XTickLabel=[];
exportgraphics(fig,'s3_conversion.png','Resolution',170)
close(fig)

function tx=firstCross(t,y,t0,up)
% first 0.55 V crossing after t0 in the given direction, linearly interpolated; Inf if none
k=find(t(1:end-1)>=t0 & ((y(1:end-1)<.55)==up) & ((y(2:end)>=.55)==up) & y(1:end-1)~=y(2:end),1);
if isempty(k), tx=Inf; else, tx=t(k)+(.55-y(k))/(y(k+1)-y(k))*(t(k+1)-t(k)); end
end
