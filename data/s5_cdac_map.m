% Unit-capacitor assignment of one CDAC array of the SAR core S5_sar (s5_cdac_map.csv; row 0 and column 0 belong to the
% ring of grounded dummies). Run inside data.
blue=[.16 .47 .84]*.35+.65; orange=[.93 .55 .18]*.4+.6; aqua=[.2 .7 .7]*.4+.6;
ink=[.1 .1 .1]; soft=[.4 .4 .4];
opts=detectImportOptions('s5_cdac_map.csv','Delimiter',',');
opts=setvartype(opts,{'kind','label'},'string');
M=readtable('s5_cdac_map.csv',opts);
M.label(ismissing(M.label))="";
kinds=["M","L","B","T","D"];
nx=max(M.col)+1; ny=max(M.row)+1; nd=sum(M.kind=="D");
assert(isequal([sum(M.kind=="M") sum(M.kind=="L") sum(M.kind=="B") sum(M.kind=="T")],[63 31 2 1]) && height(M)==nx*ny)
names=["MSB segment 32..1, 63 units","LSB segment 16..1, 31 units","bridge 2C, 2 units", ...
    "last 1C, never switched, 1 unit",sprintf("grounded dummy, %d units",nd)];
face=[blue;orange;aqua;1 1 1;.89 .89 .89];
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
text(lg,.02,.41,{'All 97 active units sample the input','on their bottom plates; there is no','separate sampling capacitor. Each of','the 11 groups is switched by one','decision.','', ...
    sprintf('97 active + %d dummy = %d units.',nd,nx*ny),'Dummies fill the blanks and form the','outer ring; both plates grounded.'},'FontSize',10,'Color',soft,'VerticalAlignment','top')
exportgraphics(fig,'s5_cdac_map.png','Resolution',170)
close(fig)
