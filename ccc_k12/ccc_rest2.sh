#!/bin/bash
#SBATCH -p cpu
#SBATCH -w bigcompute
#SBATCH -c 2
#SBATCH --mem=8G
#SBATCH -J ccc_rest2
#SBATCH -o /stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full/ccc_k12/logs_ds_rest/b%a.out
#SBATCH --array=1-334%150
D=$(sed -n "$((SLURM_ARRAY_TASK_ID+1))p" /stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full/ccc_k12/ccc_k12_rest_donors.csv)
# skip donors already started or finished by the first (compute-1) array
if [ -e /stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full/ccc_k12/logs_ds_rest/$D.log ]; then echo "skip $D"; exit 0; fi
export CIMA_BASE=/stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full CC_TYPE=truncatedMean CC_TRIM=0.1 CC_DOWNSAMPLE=1 CC_SAVE_RDS=0 LANG=C.UTF-8
/stg3/data1/eunice/bin/miniconda3/envs/r/bin/Rscript /stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full/ccc_k12/53b_cellchat_donor_k12_ds.R "$D" /stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full/ccc_k12/out_ds_rest > /stg3/data1/eunice/Projects/taiji_agent/taiji_agent_cong/taiji-agent/runs/cima_full/ccc_k12/logs_ds_rest/$D.log 2>&1
