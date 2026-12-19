% 1024-point evaluation sequence (517.578 kHz, 64 in-band bins) on the C + CC netlists of S5_sar and of S3_core11:
% a longer record than the 256-point one of s5_sar.m / s3_fft.m, to compare the two SAR layouts with less scatter.
% The weights come from the 128-point calibration sequence of each layout. Run inside data.
osr=8; rows=["binary_in_band";"calibrated_in_band";"calibrated_Nyquist"];
M=[]; names={};
for c=["s5_sar","s3"]
    cal=loadBits(c+"_cal.csv",128,3,1.075,37);
    for v=["long","long_noise"]
        ev=loadBits(c+"_"+v+".csv",1024,53,1.07,11);
        beta=weights(cal,ev);
        M=[M;report(ev,beta,osr,53)]; names=[names;cellstr(c+"_"+v+"_"+rows)];
    end
end
T=array2table(M,'VariableNames',{'SNDR_dB','ENOB_bits','SNR_dB','SFDR_dBc'},'RowNames',names);
disp(T)
writetable(T,'s5_sar_long_metrics.csv','WriteRowNames',true)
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
function [M,db,after,wide]=report(bits,beta,osr,k)
y=[ones(size(bits,1),1),bits]*beta;
raw=bits*2.^(10:-1:0)';
[before,~]=metrics(raw,k,osr);
[after,db]=metrics(y,k,osr);
[wide,~]=metrics(y,k,1);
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
