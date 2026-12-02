# Kyr-1 (Arabidopsis thaliana): TE and gene annotation

Scripts for the course "Organization and annotation of Eukaryote genomes" (UE-SBL.30004, University of Fribourg).

The pipeline is to be ran run in numerical order (`XX-` files are scripts which are called by the numbered scripts):

1. TE annotation: EDTA, TEsorter on intact LTR retrotransposons, LTR identity plots, circlize, divergence landscape (`01`-`07`)
2. Gene annotation: MAKER (`maker_control_files/`), merging, renaming, InterProScan, AED filtering, functional annotation with BLAST (`08`-`12`, `XX-run_maker.sh`)
3. Comparative genomics: GENESPACE synteny and pangenome against TAIR10 and other accessions (`13`-`16`, `XX-genespace.R`)

Jobs are submitted with Slurm (`sbatch scripts/<name>.sh`) 
