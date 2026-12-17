% Per-module figures of the post-layout core (simulated as S3_core10; S3_core11 has the same circuit and layout
% with the final port names, which are the ones used here). Run inside data.
%   s3_cdac_map.png    unit-capacitor assignment of one CDAC array (s3_cdac_map.csv)
%   s3_conversion.png  one post-layout conversion: bottom plates, top plates, clock and comparator outputs,
%                      sequencer tokens and bit latches (s3_wave.csv)
%   s3_logic_metrics.csv  comparator delay, latch delay and token margin of the 11 decisions
blue=[37 125 224]/255; orange=[244 114 48]/255; aqua=[0 184 148]/255;
ink=[.1 .1 .1]; soft=[.4 .4 .4]; grid=[.9 .9 .9];

%% CDAC unit assignment
opts=detectImportOptions('s3_cdac_map.csv','Delimiter',',');
opts=setvartype(opts,{'kind','label'},'string');
M=readtable('s3_cdac_map.csv',opts);
M.label(ismissing(M.label))="";
kinds=["M","L","B","T","D"];
nx=max(M.col)+1; ny=max(M.row)+1; nd=sum(M.kind=="D");
names=["MSB segment 32..1, 63 units","LSB segment 16..2, 30 units","bridge 2C, 2 units", ...
    "1C + 1C at the LSB end, 2 units",sprintf("grounded dummy, %d units",nd)];
face=[blue;orange;aqua;1 1 1;.89 .89 .89];
assert(isequal([sum(M.kind=="M") sum(M.kind=="L") sum(M.kind=="B") sum(M.kind=="T")],[63 30 2 2]) && height(M)==nx*ny)
fig=figure('Visible','off','Color','w','Position',[100 100 900 900]);
ax=axes(fig,'Position',[.07 .07 .5 .86]); hold(ax,'on')
for k=1:5
    T=M(M.kind==kinds(k),:);
    for j=1:height(T)
        edge='w'; if kinds(k)=="T", edge=soft; end
        rectangle(ax,'Position',[T.col(j)+.04 T.row(j)+.04 .92 .92],'FaceColor',face(k,:),'EdgeColor',edge,'LineWidth',.75);
        text(ax,T.col(j)+.5,T.row(j)+.5,char(T.label(j)),'HorizontalAlignment','center','FontSize',10,'Color',ink)
    end
end
axis(ax,'equal'); xlim(ax,[0 nx]); ylim(ax,[0 ny]); ax.Box='off'; ax.TickLength=[0 0];
ax.XTick=.5:1:nx-.5; ax.XTickLabel=0:nx-1; ax.YTick=.5:1:ny-.5; ax.YTickLabel=0:ny-1; ax.FontSize=10;
ax.XColor=soft; ax.YColor=soft;
xlabel(ax,sprintf('column  (0 = next to the logic, %d = outer edge)',nx-1),'Color',ink)
ylabel(ax,'row  (0 = bottom)','Color',ink)
title(ax,sprintf('CDAC array, one side: %d x %d identical 6.16 fF unit capacitors',nx,ny),'FontSize',12,'FontWeight','normal','Color',ink)
lg=axes(fig,'Position',[.6 .07 .39 .86],'Visible','off'); xlim(lg,[0 1]); ylim(lg,[0 1]); hold(lg,'on')
for k=1:5
    y=.78-.07*(k-1);
    edge='w'; if kinds(k)=="T", edge=soft; end
    rectangle(lg,'Position',[.02 y-.02 .06 .04],'FaceColor',face(k,:),'EdgeColor',edge,'LineWidth',.75);
    text(lg,.11,y,names(k),'FontSize',10,'Color',ink,'VerticalAlignment','middle')
end
text(lg,.02,.88,{'number = units in that group','Cb = bridge between the two segments'},'FontSize',10,'Color',soft)
text(lg,.02,.41,{'All 97 active units sample the input','on their bottom plates; there is no','separate sampling capacitor. The','1C + 1C units are sampled but never','switched.','', ...
    sprintf('97 active + %d dummy = %d units.',nd,nx*ny),'Dummies fill the blanks and form the','outer ring; both plates grounded.'},'FontSize',10,'Color',soft,'VerticalAlignment','top')
exportgraphics(fig,'s3_cdac_map.png','Resolution',170)
close(fig)

%% one conversion
W=readtable('s3_wave.csv');
t=W.time_ns;
cr=@(y,t0,up) firstCross(t,y,t0,up);
rows=strings(0,1); val=zeros(0,1);
dcmp=zeros(11,1); dlat=zeros(11,1); dtok=nan(11,1); code=zeros(11,1);
for i=0:10
    tc=cr(W.CLK,127+6.5*i,true);                 % comparator clock of decision i
    td=min([cr(W.dp,tc,true),cr(W.dn,tc,true)]); % comparator output
    tl=min([cr(W.("D"+(10-i)),tc,true),cr(W.("b"+i),tc,true)]);   % bit latch i (output D(10-i), internal complement b_i), enabled by the on-chip token w_i
    dcmp(i+1)=(td-tc)*1e3; dlat(i+1)=(tl-td)*1e3;
    if i<10                                      % the next token must be up before the next clock edge
        dtok(i+1)=(tc+6.5-cr(W.("w"+(i+1)),tc,true))*1e3;
    end
    code(i+1)=W.("D"+(10-i))(end)>.55;
end
Tm=table((0:10)',"D"+string((10:-1:0)'),code,round(dcmp),round(dlat),round(dtok),'VariableNames',{'decision','output','bit','comparator_delay_ps','latch_delay_ps','token_margin_ps'});
writetable(Tm,'s3_logic_metrics.csv')
disp(Tm)
fprintf('comparator delay %d..%d ps, latch delay %d..%d ps, token margin %d..%d ps\n',round(min(dcmp)),round(max(dcmp)),round(min(dlat)),round(max(dlat)),round(min(dtok)),round(max(dtok)))

fig=figure('Visible','off','Color','w','Position',[100 100 1120 940]);
tl=tiledlayout(fig,9,1,'TileSpacing','compact','Padding','compact');
x0=100; x1=200;
k=find(t>=112,1);
% bottom plates of the largest group
ax0=nexttile(tl,1,[2 1]); hold(ax0,'on')
patch(ax0,[100.6 124.1 124.1 100.6],[-.08 -.08 1.3 1.3],[.94 .94 .94],'EdgeColor','none')
plot(ax0,t,W.VINN,'--','Color',soft,'LineWidth',.9)
plot(ax0,t,W.VINP,'--','Color',soft,'LineWidth',.9)
plot(ax0,t,W.lo0,'Color',blue,'LineWidth',1.5)
plot(ax0,t,W.hi0,'Color',orange,'LineWidth',1.5)
text(ax0,112,W.lo0(k)-.13,'lo0 follows VINN','HorizontalAlignment','center','Color',ink,'FontSize',10)
text(ax0,112,W.hi0(k)+.13,'hi0 follows VINP','HorizontalAlignment','center','Color',ink,'FontSize',10)
text(ax0,199.5,W.VINP(end)-.11,'VINP','HorizontalAlignment','right','Color',soft,'FontSize',10)
text(ax0,199.5,W.VINN(end)+.11,'VINN','HorizontalAlignment','right','Color',soft,'FontSize',10)
text(ax0,126,.67,'VCM','Color',ink,'FontSize',10,'HorizontalAlignment','center')
text(ax0,165,.55,'after decision 0: VDD or VSS','HorizontalAlignment','center','Color',soft,'FontSize',10)
ylim(ax0,[-.08 1.3]); ax0.YTick=[0 .55 1.1]; ylabel(ax0,'bottom plates (V)')
title(ax0,'One post-layout conversion of the SAR core  |  TT, 1.1 V, R + C extraction  |  sample 1 of the evaluation sequence','FontSize',12,'FontWeight','normal','Color',ink,'Interpreter','none')
% top plates
ax1=nexttile(tl,3,[2 1]); hold(ax1,'on')
ya=min([W.ip;W.im])-.06; yb=max([W.ip;W.im])+.1;
patch(ax1,[100.1 123.1 123.1 100.1],[ya ya yb yb],[.94 .94 .94],'EdgeColor','none')
text(ax1,112,yb-.045,'sample: top plates at VCM','HorizontalAlignment','center','Color',soft,'FontSize',10)
text(ax1,162,yb-.045,'11 decisions, 6.5 ns each','HorizontalAlignment','center','Color',soft,'FontSize',10)
plot(ax1,t,W.ip,'Color',blue,'LineWidth',1.5)
plot(ax1,t,W.im,'Color',orange,'LineWidth',1.5)
k=find(t>=126,1);
text(ax1,126,W.ip(k)+.045*sign(W.ip(k)-W.im(k)),'ip','Color',ink,'FontSize',10,'HorizontalAlignment','center')
text(ax1,126,W.im(k)-.045*sign(W.ip(k)-W.im(k)),'im','Color',ink,'FontSize',10,'HorizontalAlignment','center')
ylim(ax1,[ya yb]); ylabel(ax1,'top plates (V)')
% comparator clock and outputs
ax2=nexttile(tl,5,[1 1]); hold(ax2,'on')
plot(ax2,t,W.CLK,'Color',[.72 .72 .72],'LineWidth',1)
plot(ax2,t,W.dp,'Color',blue,'LineWidth',1.2)
plot(ax2,t,W.dn,'Color',orange,'LineWidth',1.2)
ylim(ax2,[-.1 1.55]); ax2.YTick=[0 1.1]; ylabel(ax2,'CLK, cmp out (V)')
text(ax2,101,1.33,'grey: CLK, the only timing input','Color',soft,'FontSize',10)
kp=find(W.dp>.55,1); kn=find(W.dn>.55,1);
text(ax2,t(kp)+2,1.33,'dp','Color',ink,'FontSize',10,'HorizontalAlignment','center'); text(ax2,t(kn)+2,1.33,'dn','Color',ink,'FontSize',10,'HorizontalAlignment','center')
% bit latches as a raster, D10 (decision 0) on top; the grey band is the on-chip token w_i that enables latch i
ax3=nexttile(tl,6,[4 1]); hold(ax3,'on')
for i=0:10
    y=10-i;
    patch(ax3,[t;flipud(t)],[y+.7*W.("w"+i)/1.1;y*ones(size(t))],[.86 .86 .86],'EdgeColor','none')
    plot(ax3,t,y+.7*W.("D"+(10-i))/1.1,'Color',blue,'LineWidth',1.1)
    plot(ax3,t,y+.7*W.("b"+i)/1.1,'Color',orange,'LineWidth',1.1)
    text(ax3,x1+.6,y+.3,sprintf('%d',code(i+1)),'FontSize',9,'Color',ink)
end
ylim(ax3,[-.2 11.9]); ax3.YTick=(0:10)+.3; ax3.YTickLabel="D"+string(0:10);
ylabel(ax3,'bit latches'); xlabel(ax3,'time (ns)')
text(ax3,101,11.4,'grey: token w of the sequencer; output D (blue) and its internal complement b (orange); the latched value of D is printed at the right','Color',soft,'FontSize',10,'Interpreter','none')
for ax=[ax0 ax1 ax2 ax3]
    xlim(ax,[x0 x1]); ax.Box='off'; ax.FontSize=10; ax.XColor=soft; ax.YColor=soft; ax.GridColor=grid; ax.GridAlpha=1;
    ax.XGrid='on'; ax.TickDir='out'; ax.Layer='bottom'; ax.YLabel.Color=ink; ax.XLabel.Color=ink;
end
ax0.XTickLabel=[]; ax1.XTickLabel=[]; ax2.XTickLabel=[];
exportgraphics(fig,'s3_conversion.png','Resolution',170)
close(fig)

function tx=firstCross(t,y,t0,up)
% first 0.55 V crossing after t0 in the given direction, linearly interpolated; Inf if none
k=find(t(1:end-1)>=t0 & ((y(1:end-1)<.55)==up) & ((y(2:end)>=.55)==up) & y(1:end-1)~=y(2:end),1);
if isempty(k), tx=Inf; else, tx=t(k)+(.55-y(k))/(y(k+1)-y(k))*(t(k+1)-t(k)); end
end
