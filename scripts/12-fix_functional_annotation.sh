#!/bin/bash
#SBATCH --job-name=functional_fix
#SBATCH --partition=pibu_el8
#SBATCH --account=class-sbl-30004-ws-2026
#SBATCH --nodes=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=8G
#SBATCH --time=00:30:00
#SBATCH --output=logs/%x_%j.out
#SBATCH --error=logs/%x_%j.err

# Re-runs the UniProt annotation step of 11-run_blastp_functional.sh.
# BLAST reports hits as "Q67YI9", but maker_functional_* look them up by the full FASTA
# ID "sp|Q67YI9|EPN2_ARATH", so no hit matched and every protein got "unknown function".
set -euo pipefail

WORKDIR=/data/users/mvaldivia/euka_genome_TE_annot
COURSEDIR=/data/courses/genome_annotation_resources/2026
FINALDIR="$WORKDIR/output/MAKER/final"
PROTEINS="$FINALDIR/assembly.all.maker.proteins.fasta.renamed.filtered.fasta"
GENES="$FINALDIR/filtered.genes.renamed.gff3"
UNIPROT="$COURSEDIR/data/uniprot_viridiplantae_reviewed.fa"
MAKER_SIF="$COURSEDIR/containers/MAKER_3.01.03.sif"
OUTDIR="$WORKDIR/output/comparisons"

cd "$OUTDIR"
# accession -> full header ID, then swap column 2 of the best hits
awk -F'|' '/^>/ { split($0, a, " "); id = substr(a[1], 2); print $2 "\t" id }' "$UNIPROT" > uniprot_acc2id.tsv
awk -F'\t' 'BEGIN{OFS="\t"} NR==FNR {m[$1]=$2; next} ($2 in m) {$2=m[$2]; print; next} {print > "/dev/stderr"}' \
    uniprot_acc2id.tsv blastp_uniprot.besthits.tsv > blastp_uniprot.besthits.fullid.tsv

MAKER=(apptainer exec --cleanenv --env TMPDIR=/tmp --bind /data --bind "$WORKDIR" --bind "$OUTDIR/tmp":/tmp --pwd "$OUTDIR" "$MAKER_SIF")
"${MAKER[@]}" maker_functional_fasta "$UNIPROT" "$OUTDIR/blastp_uniprot.besthits.fullid.tsv" "$PROTEINS" \
    > "$OUTDIR/maker_proteins.filtered.Uniprot.fasta"
"${MAKER[@]}" maker_functional_gff "$UNIPROT" "$OUTDIR/blastp_uniprot.besthits.fullid.tsv" "$GENES" \
    > "$OUTDIR/filtered.genes.Uniprot.gff3"

echo "besthits: $(wc -l < blastp_uniprot.besthits.tsv)  mapped: $(wc -l < blastp_uniprot.besthits.fullid.tsv)"
echo "proteins annotated 'Similar to': $(grep -c 'Similar to' maker_proteins.filtered.Uniprot.fasta)"
echo "GFF lines: $(wc -l < filtered.genes.Uniprot.gff3)"
