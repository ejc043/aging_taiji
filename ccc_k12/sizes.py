
import pandas as pd, glob, numpy as np
rows=[]
for f in glob.glob("/stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full/ccc_k12/out/*_group_sizes.csv"):
    d=f.split("/")[-1].replace("_group_sizes.csv",""); g=pd.read_csv(f); g["donor"]=d; rows.append(g)
G=pd.concat(rows); G[["ct","side"]]=G.group.str.split("|",expand=True)
P=G.pivot_table(index=["donor","ct"],columns="side",values="N").dropna()
P["ratio"]=P.C0/P.other
print(len(P)); print(P.groupby("ct").agg(n=("ratio","size"),med_C0=("C0","median"),med_other=("other","median"),med_ratio=("ratio","median")).round(1).to_string())
print("overall median ratio",P.ratio.median().round(2),"frac C0 larger",(P.ratio>1).mean().round(2))
P.reset_index().to_csv("/stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full/ccc_k12/fig4/group_sizes_C0_vs_other.csv",index=False)
T=pd.read_csv("/stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full/ccc_k12/fig4/A_comparison_totals.csv"); T=T.merge(P.reset_index().rename(columns={"ct":"s_ct"}),on=["donor","s_ct"])
from scipy.stats import spearmanr
print("rho(log size ratio, lr_n)",spearmanr(np.log2(T.ratio),T.lr_n)); print("rho(log size ratio, lr_s)",spearmanr(np.log2(T.ratio),T.lr_s))
sub=T[T.ratio<=1]; print("comparisons with C0 <= other size:",len(sub),"median lr_n",sub.lr_n.median().round(3),"lr_s",sub.lr_s.median().round(3),"frac lr_s>0",(sub.lr_s>0).mean().round(2))
