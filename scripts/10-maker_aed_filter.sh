#!/bin/bash
#SBATCH --job-name=maker_filter
#SBATCH --partition=pibu_el8
#SBATCH --account=class-sbl-30004-ws-2026
#SBATCH --nodes=1
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=01:00:00
#SBATCH --output=logs/%x_%j.out
#SBATCH --error=logs/%x_%j.err

# Runs after 09-maker_rename_interproscan.sh:
#   sbatch --dependency=afterok:<job09> scripts/10-maker_aed_filter.sh
set -euo pipefail

COURSEDIR=/data/courses/genome_annotation_resources/2026
WORKDIR=/data/users/mvaldivia/euka_genome_TE_annot
OUTDIR="$WORKDIR/output/MAKER"
FINALDIR="$OUTDIR/final"
MAKER_SIF="$COURSEDIR/containers/MAKER_3.01.03.sif"
ANALYSIS_SIF="$COURSEDIR/containers/Annotation_analysis_R4.4.sif"
protein="assembly.all.maker.proteins.fasta"
transcript="assembly.all.maker.transcripts.fasta"
gff="assembly.all.maker.noseq.gff"

unset SINGULARITY_BIND APPTAINER_BIND SINGULARITY_TMPDIR
cd "$FINALDIR"
MAKER=(apptainer exec --cleanenv --env TMPDIR=/tmp --bind "$OUTDIR/tmp":/tmp --bind "$COURSEDIR" --bind "$WORKDIR" --pwd "$FINALDIR" "$MAKER_SIF")
SEQKIT=(apptainer exec --cleanenv --bind "$COURSEDIR" --bind "$WORKDIR" --pwd "$FINALDIR" "$ANALYSIS_SIF")

# Cumulative distribution of AED (0 = perfect evidence support, 1 = none)
"${MAKER[@]}" perl /usr/local/bin/AED_cdf_generator.pl -b 0.025 ${gff}.renamed.gff > assembly.all.maker.renamed.gff.AED.txt

# Keep transcripts with AED < 1 and/or a Pfam domain
"${MAKER[@]}" perl /usr/local/bin/quality_filter.pl -s ${gff}.renamed.iprscan.gff > ${gff}_iprscan_quality_filtered.gff

# Keep only gene features and their subfeatures
grep -P "\tgene\t|\tCDS\t|\texon\t|\tfive_prime_UTR\t|\tthree_prime_UTR\t|\tmRNA\t" \
    ${gff}_iprscan_quality_filtered.gff > filtered.genes.renamed.gff3
sed -i '1i##gff-version 3' filtered.genes.renamed.gff3
cut -f3 filtered.genes.renamed.gff3 | sort | uniq

# Matching transcript and protein FASTA files
grep -P "\tmRNA\t" filtered.genes.renamed.gff3 | awk '{print $9}' | cut -d ';' -f1 | sed 's/ID=//g' > list.txt
"${SEQKIT[@]}" seqkit grep -f list.txt ${transcript}.renamed.fasta -o ${transcript}.renamed.filtered.fasta
"${SEQKIT[@]}" seqkit grep -f list.txt ${protein}.renamed.fasta -o ${protein}.renamed.filtered.fasta

echo "genes before filter: $(awk '$3=="gene"' ${gff}.renamed.gff | wc -l)"
echo "genes after filter:  $(awk '$3=="gene"' filtered.genes.renamed.gff3 | wc -l)"
echo "mRNAs before filter: $(awk '$3=="mRNA"' ${gff}.renamed.gff | wc -l)"
echo "mRNAs after filter:  $(wc -l < list.txt)"
