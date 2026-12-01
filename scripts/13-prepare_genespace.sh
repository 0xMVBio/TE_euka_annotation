#!/bin/bash
# Prepares the five BED/FASTA pairs for GENESPACE (Week 4-5 PDF, Step 1).
# Light enough for the login node: bash scripts/13-prepare_genespace.sh
set -euo pipefail

COURSEDIR=/data/courses/genome_annotation_resources/2026
WORKDIR=/data/users/mvaldivia/euka_genome_TE_annot
Accession=Kyr_1   # GENESPACE does not allow "-"
OTHERS=(Etna_2 Ice_1 Taz_0)

FINALDIR="$WORKDIR/output/MAKER/final"
GENES="$FINALDIR/filtered.genes.renamed.gff3"
PROTEINS="$FINALDIR/assembly.all.maker.proteins.fasta.renamed.filtered.fasta"
LONGEST="$FINALDIR/assembly.all.maker.proteins.fasta.renamed.longest.fasta"
G="$WORKDIR/output/comparisons/GENESPACE"
mkdir -p "$G/bed" "$G/peptide" "$G/tmp"

# One protein per gene: keep the longest isoform (gene ID = transcript ID without -RA/-RB...)
awk '
  function flush() { if (id != "" && (!(g in best) || length(seq) > len[g])) { best[g]=id; len[g]=length(seq); s[g]=seq } }
  /^>/ { flush(); id=substr($1,2); g=id; sub(/-R[A-Z]+$/,"",g); seq=""; next }
  { seq = seq $0 }
  END { flush(); for (k in best) printf(">%s\n%s\n", best[k], s[k]) }
' "$PROTEINS" | awk '/^>/{print; next} {print}' > "$LONGEST"

# Your accession: BED (0-based start) and FASTA with IDs = gene IDs
grep -P "\tgene\t" "$GENES" | \
  awk 'BEGIN{OFS="\t"} {split($9,a,";"); split(a[1],b,"="); print $1, $4-1, $5, b[2]}' > "$G/bed/${Accession}.bed"
sed '/^>/s/ .*//' "$LONGEST" | sed '/^>/s/-R[A-Z]*$//' > "$G/peptide/${Accession}.fa"

cp "$COURSEDIR/data/TAIR10.bed" "$G/bed/TAIR10.bed"
cp "$COURSEDIR/data/TAIR10.fa" "$G/peptide/TAIR10.fa"
for other in "${OTHERS[@]}"; do
  cp "$COURSEDIR/data/Lian_et_al/GENESPACE/bed/${other}.bed" "$G/bed/${other}.bed"
  cp "$COURSEDIR/data/Lian_et_al/GENESPACE/peptide/${other}.fa" "$G/peptide/${other}.fa"
done

# Validate: BED IDs and FASTA IDs must be identical sets, with no duplicates
for acc in "$Accession" TAIR10 "${OTHERS[@]}"; do
  cut -f4 "$G/bed/$acc.bed" | sort > "$G/tmp/$acc.bed.ids"
  grep '>' "$G/peptide/$acc.fa" | sed 's/>//; s/ .*//' | sort > "$G/tmp/$acc.fa.ids"
  dup_bed=$(uniq -d "$G/tmp/$acc.bed.ids" | wc -l)
  dup_fa=$(uniq -d "$G/tmp/$acc.fa.ids" | wc -l)
  only_bed=$(comm -23 "$G/tmp/$acc.bed.ids" "$G/tmp/$acc.fa.ids" | wc -l)
  only_fa=$(comm -13 "$G/tmp/$acc.bed.ids" "$G/tmp/$acc.fa.ids" | wc -l)
  echo "$acc  genes=$(wc -l < "$G/tmp/$acc.bed.ids")  dupBED=$dup_bed dupFA=$dup_fa onlyBED=$only_bed onlyFA=$only_fa"
done
