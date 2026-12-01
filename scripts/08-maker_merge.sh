#!/bin/bash
#SBATCH --job-name=maker_merge
#SBATCH --partition=pibu_el8
#SBATCH --account=class-sbl-30004-ws-2026
#SBATCH --nodes=1
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=01:00:00
#SBATCH --output=logs/%x_%j.out
#SBATCH --error=logs/%x_%j.err

# Submit from the project root: sbatch scripts/08-maker_merge.sh
set -euo pipefail

COURSEDIR=/data/courses/genome_annotation_resources/2026
WORKDIR=/data/users/mvaldivia/euka_genome_TE_annot
OUTDIR="$WORKDIR/output/MAKER"
MAKER_SIF="$COURSEDIR/containers/MAKER_3.01.03.sif"

unset SINGULARITY_BIND APPTAINER_BIND SINGULARITY_TMPDIR
mkdir -p "$OUTDIR/tmp"
cd "$OUTDIR"
shopt -s nullglob
INDEXES=(*.maker.output/*_master_datastore_index.log)
test "${#INDEXES[@]}" -eq 1
INDEX="${INDEXES[0]}"

RUN=(apptainer exec --cleanenv --env TMPDIR=/tmp --bind "$OUTDIR/tmp":/tmp --bind "$COURSEDIR" --bind "$WORKDIR" --pwd "$OUTDIR" "$MAKER_SIF")
"${RUN[@]}" gff3_merge -d "$INDEX" -o assembly.all.maker.gff
"${RUN[@]}" gff3_merge -n -d "$INDEX" -o assembly.all.maker.noseq.gff
"${RUN[@]}" fasta_merge -d "$INDEX" -o assembly

echo "genes: $(awk '$3=="gene"' assembly.all.maker.noseq.gff | wc -l)"
echo "mRNAs: $(awk '$3=="mRNA"' assembly.all.maker.noseq.gff | wc -l)"
