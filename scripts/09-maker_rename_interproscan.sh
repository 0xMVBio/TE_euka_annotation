#!/bin/bash
#SBATCH --job-name=maker_rename_ipr
#SBATCH --partition=pibu_el8
#SBATCH --account=class-sbl-30004-ws-2026
#SBATCH --nodes=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --time=02:00:00
#SBATCH --output=logs/%x_%j.out
#SBATCH --error=logs/%x_%j.err

# Submit from the project root, after 08-maker_merge.sh succeeded:
#   sbatch scripts/09-maker_rename_interproscan.sh
set -euo pipefail

COURSEDIR=/data/courses/genome_annotation_resources/2026
WORKDIR=/data/users/mvaldivia/euka_genome_TE_annot
OUTDIR="$WORKDIR/output/MAKER"
FINALDIR="$OUTDIR/final"
MAKER_SIF="$COURSEDIR/containers/MAKER_3.01.03.sif"
INTERPROSCAN_SIF="$COURSEDIR/containers/InterProScan_5.70.sif"
prefix=Kyr1  # GENESPACE does not accept "-" in names, so Kyr-1 is written without the hyphen

protein="assembly.all.maker.proteins.fasta"
transcript="assembly.all.maker.transcripts.fasta"
gff="assembly.all.maker.noseq.gff"

unset SINGULARITY_BIND APPTAINER_BIND SINGULARITY_TMPDIR
mkdir -p "$FINALDIR/tmp"
cd "$OUTDIR"
# Work on copies; the merged MAKER files stay untouched
cp "$OUTDIR/$gff" "$FINALDIR/${gff}.renamed.gff"
cp "$OUTDIR/$protein" "$FINALDIR/${protein}.renamed.fasta"
cp "$OUTDIR/$transcript" "$FINALDIR/${transcript}.renamed.fasta"
cd "$FINALDIR"

MAKER=(apptainer exec --cleanenv --env TMPDIR=/tmp --bind "$OUTDIR/tmp":/tmp --bind "$COURSEDIR" --bind "$WORKDIR" --pwd "$FINALDIR" "$MAKER_SIF")

# 1. Consistent gene/transcript/protein IDs
"${MAKER[@]}" maker_map_ids --prefix "$prefix" --justify 7 ${gff}.renamed.gff > id.map
"${MAKER[@]}" map_gff_ids id.map ${gff}.renamed.gff
"${MAKER[@]}" map_fasta_ids id.map ${protein}.renamed.fasta
"${MAKER[@]}" map_fasta_ids id.map ${transcript}.renamed.fasta

# 2. InterProScan (Pfam) on the renamed proteins
apptainer exec --cleanenv --pwd "$FINALDIR" \
    --bind $COURSEDIR/data/interproscan-5.70-102.0/data:/opt/interproscan/data \
    --bind "$COURSEDIR" --bind "$WORKDIR" \
    --bind "$FINALDIR/tmp":/temp \
    "$INTERPROSCAN_SIF" \
    /opt/interproscan/interproscan.sh \
    -appl pfam --disable-precalc -f TSV \
    --goterms --iprlookup --seqtype p \
    -i ${protein}.renamed.fasta -o output.iprscan

# 3. Add the InterProScan results to the GFF3
"${MAKER[@]}" ipr_update_gff ${gff}.renamed.gff output.iprscan > ${gff}.renamed.iprscan.gff
