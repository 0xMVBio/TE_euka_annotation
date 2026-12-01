#!/bin/bash
#SBATCH --job-name=TE_downstream
#SBATCH --partition=pibu_el8
#SBATCH --account=class-sbl-30004-ws-2026
#SBATCH --nodes=1
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=04:00:00
#SBATCH --output=logs/%x_%j.out
#SBATCH --error=logs/%x_%j.err

# Submit from the project root: sbatch scripts/07-TE_downstream.sh
set -euo pipefail

COURSEDIR=/data/courses/genome_annotation_resources/2026
WORKDIR=/data/users/mvaldivia/euka_genome_TE_annot
SIF="$COURSEDIR/containers/Annotation_analysis_R4.4.sif"
TESORTER_SIF="$COURSEDIR/containers/TEsorter_1.3.0.sif"
EDTA="$WORKDIR/output/EDTA"
ANNO="$EDTA/assembly.fasta.mod.EDTA.anno"
RES="$WORKDIR/results/TE_annotation"
GENOME="$(readlink -f "$EDTA/assembly.fasta")"
genome=assembly.fasta

unset SINGULARITY_BIND APPTAINER_BIND SINGULARITY_TMPDIR
RUN=(apptainer exec -C --bind "$WORKDIR" --bind "$COURSEDIR" --bind "$(dirname "$GENOME")")
mkdir -p "$RES/plots" "$WORKDIR/output/TE_library_TEsorter"

# 1. Copy the EDTA genome-wide TE summary into the results folder
cp "$EDTA/$genome.mod.EDTA.TEanno.sum" "$RES/"

# 2. circlize density plots (04-annotation_circlize.R expects these files in its cwd)
cd "$RES"
ln -sf "$GENOME" assembly.fasta
ln -sf "$EDTA/$genome.mod.EDTA.TEanno.gff3" .
"${RUN[@]}" --pwd "$RES" "$SIF" samtools faidx assembly.fasta
"${RUN[@]}" --pwd "$RES" "$SIF" Rscript --vanilla "$WORKDIR/scripts/04-annotation_circlize.R"

# 3. Divergence landscape: drop 0% divergence lines (self-matches), then bin in 1% steps
cd "$ANNO"
awk 'NR == 1 || $2 != 0' "$genome.mod.EDTA.RM.out" > "$genome.mod.EDTA.RM.nonzero.out"
"${RUN[@]}" --pwd "$ANNO" "$SIF" \
    perl "$WORKDIR/scripts/05-parseRM.pl" -i "$genome.mod.EDTA.RM.nonzero.out" -l 50,1 -v
cp "$ANNO"/*.nonzero.out.landscape.Div.Rname.tab "$RES/" 2>/dev/null || true
ls "$ANNO" | grep -i landscape > "$RES/parseRM_landscape_files.txt" || true

# 4. TEsorter on the Copia and Gypsy sequences of the EDTA library
cd "$WORKDIR/output/TE_library_TEsorter"
LIB="$EDTA/$genome.mod.EDTA.TElib.fa"
"${RUN[@]}" --pwd "$PWD" "$SIF" seqkit grep -r -p "Copia" "$LIB" > Copia_sequences.fa
"${RUN[@]}" --pwd "$PWD" "$SIF" seqkit grep -r -p "Gypsy" "$LIB" > Gypsy_sequences.fa
for f in Copia_sequences.fa Gypsy_sequences.fa; do
    "${RUN[@]}" --pwd "$PWD" "$TESORTER_SIF" TEsorter "$f" -db rexdb-plant -p "$SLURM_CPUS_PER_TASK"
done
