#!/bin/bash
#SBATCH --job-name=blastp_functional
#SBATCH --partition=pibu_el8
#SBATCH --account=class-sbl-30004-ws-2026
#SBATCH --nodes=1
#SBATCH --cpus-per-task=20
#SBATCH --mem=16G
#SBATCH --time=03:00:00
#SBATCH --output=logs/%x_%j.out
#SBATCH --error=logs/%x_%j.err

# Runs after 10-maker_aed_filter.sh:
#   sbatch --dependency=afterok:<job10> scripts/11-run_blastp_functional.sh
set -euo pipefail

WORKDIR=/data/users/mvaldivia/euka_genome_TE_annot
COURSEDIR=/data/courses/genome_annotation_resources/2026
FINALDIR="$WORKDIR/output/MAKER/final"
PROTEINS="$FINALDIR/assembly.all.maker.proteins.fasta.renamed.filtered.fasta"
GENES="$FINALDIR/filtered.genes.renamed.gff3"
UNIPROT="$COURSEDIR/data/uniprot_viridiplantae_reviewed.fa"
TAIR10="$COURSEDIR/data/TAIR10_pep_20110103_representative_gene_model"
MAKER_SIF="$COURSEDIR/containers/MAKER_3.01.03.sif"
OUTDIR="$WORKDIR/output/comparisons"

mkdir -p "$OUTDIR/tmp"
cd "$OUTDIR"
module load BLAST+/2.15.0-gompi-2021a

# The reference databases are already indexed in the course directory
blastp -query "$PROTEINS" -db "$UNIPROT" -num_threads 10 -outfmt 6 \
    -evalue 1e-5 -max_target_seqs 10 -out "$OUTDIR/blastp_uniprot.tsv" &
uniprot_job=$!
blastp -query "$PROTEINS" -db "$TAIR10" -num_threads 10 -outfmt 6 \
    -evalue 1e-5 -max_target_seqs 10 -out "$OUTDIR/blastp_TAIR10.tsv" &
tair_job=$!
wait "$uniprot_job"
wait "$tair_job"

# Keep the highest-scoring hit for each query protein
for reference in uniprot TAIR10; do
    sort -k1,1 -k12,12gr -k11,11g "$OUTDIR/blastp_${reference}.tsv" | \
        awk -F '\t' '!seen[$1]++' > "$OUTDIR/blastp_${reference}.besthits.tsv"
done

# Add UniProt functions to the protein FASTA and the GFF3
MAKER=(apptainer exec --cleanenv --env TMPDIR=/tmp --bind /data --bind "$WORKDIR" --bind "$OUTDIR/tmp":/tmp --pwd "$OUTDIR" "$MAKER_SIF")
"${MAKER[@]}" maker_functional_fasta "$UNIPROT" "$OUTDIR/blastp_uniprot.besthits.tsv" "$PROTEINS" \
    > "$OUTDIR/maker_proteins.filtered.Uniprot.fasta"
"${MAKER[@]}" maker_functional_gff "$UNIPROT" "$OUTDIR/blastp_uniprot.besthits.tsv" "$GENES" \
    > "$OUTDIR/filtered.genes.Uniprot.gff3"

echo "proteins:               $(grep -c '>' "$PROTEINS")"
echo "with UniProt best hit:  $(wc -l < "$OUTDIR/blastp_uniprot.besthits.tsv")"
echo "with TAIR10 best hit:   $(wc -l < "$OUTDIR/blastp_TAIR10.besthits.tsv")"
