#!/bin/bash
#SBATCH --job-name=busco_annotation
#SBATCH --partition=pshort_el8
#SBATCH --account=class-sbl-30004-ws-2026
#SBATCH --nodes=1
#SBATCH --cpus-per-task=16
#SBATCH --mem=32G
#SBATCH --time=02:00:00
#SBATCH --output=logs/%x_%j.out
#SBATCH --error=logs/%x_%j.err

# Submit from the project root: sbatch scripts/21-run_busco_agat.sh
set -euo pipefail

COURSEDIR=/data/courses/genome_annotation_resources/2026
WORKDIR=/data/users/mvaldivia/euka_genome_TE_annot
FINALDIR="$WORKDIR/output/MAKER/final"
BUSCO_SIF=/containers/apptainer/busco_5.7.1.sif
# brassicales_odb10 was already downloaded for the assembly course
BUSCO_DL=/data/users/mvaldivia/genome_assembly_course/busco_downloads
AGAT_SIF="$COURSEDIR/containers/AGAT_v1.4.1.sif"
protein="assembly.all.maker.proteins.fasta"
transcript="assembly.all.maker.transcripts.fasta"

cd "$FINALDIR"

# One longest record per gene (gene = ID before -RA/-RB...); the protein file already exists from 13-prepare_genespace.sh
longest() {
  awk '
    function flush() { if (id != "" && (!(g in best) || length(seq) > len[g])) { best[g]=id; len[g]=length(seq); s[g]=seq } }
    /^>/ { flush(); id=substr($1,2); g=id; sub(/-R[A-Z]+$/,"",g); seq=""; next }
    { seq = seq $0 }
    END { flush(); for (k in best) printf(">%s\n%s\n", best[k], s[k]) }' "$1"
}
longest ${transcript}.renamed.filtered.fasta > ${transcript}.renamed.longest.fasta
test -s ${protein}.renamed.longest.fasta
echo "longest proteins: $(grep -c '>' ${protein}.renamed.longest.fasta)  longest transcripts: $(grep -c '>' ${transcript}.renamed.longest.fasta)"

BUSCO=(apptainer exec --bind /data:/data "$BUSCO_SIF" busco -l brassicales_odb10 --download_path "$BUSCO_DL" --offline -c 8 -f)
"${BUSCO[@]}" -i ${protein}.renamed.longest.fasta -o busco_proteins -m proteins &
p1=$!
"${BUSCO[@]}" -i ${transcript}.renamed.longest.fasta -o busco_transcripts -m transcriptome &
p2=$!
wait "$p1"
wait "$p2"

apptainer exec --cleanenv --bind "$COURSEDIR" --bind "$WORKDIR" --pwd "$FINALDIR" "$AGAT_SIF" \
    agat_sp_statistics.pl --gff filtered.genes.renamed.gff3 --output annotation.stat

grep -h "C:" busco_proteins/short_summary*.txt busco_transcripts/short_summary*.txt
