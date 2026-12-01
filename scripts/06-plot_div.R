library(reshape2)
# library(hrbrthemes)
library(tidyverse)
library(data.table)


# get data from parameter

data <- "results/TE_annotation/assembly.fasta.mod.EDTA.RM.nonzero.out.landscape.Div.Rname.tab"

# skip the parseRM title and column-name lines
rep_table <- fread(data, header = FALSE, sep = "\t", skip = 2)
rep_table %>% head()
# How does the data look like?

colnames(rep_table) <- c("Rname", "Rclass", "Rfam", 1:50)
rep_table <- rep_table %>% filter(Rfam != "unknown")
rep_table$fam <- paste(rep_table$Rclass, rep_table$Rfam, sep = "/")

table(rep_table$fam)
# How many elements are there in each Superfamily?

rep_table.m <- melt(rep_table)


# Arrange the data so that they are in the following order:
# LTR/Copia, LTR/Gypsy, all types of DNA transposons (TIR transposons), DNA/Helitron, all types of MITES
course_order <- c(
  "LTR/Copia", "LTR/Gypsy", "DNA/DTA", "DNA/DTC", "DNA/DTH", "DNA/DTM", "DNA/DTT", "DNA/Helitron",
  "MITE/DTA", "MITE/DTC", "MITE/DTH", "MITE/DTM"
)
# Families in the data but not in the course list (e.g. LINE/L1, DNA/MULE-MuDR) are appended
# so they are not turned into NA
all_fams <- unique(as.character(rep_table.m$fam))
rep_table.m$fam <- factor(rep_table.m$fam, levels = c(intersect(course_order, all_fams), sort(setdiff(all_fams, course_order))))
stopifnot(!any(is.na(rep_table.m$fam)))
fam_colors <- colorRampPalette(RColorBrewer::brewer.pal(12, "Paired"))(nlevels(rep_table.m$fam))

rep_table.m$distance <- as.numeric(rep_table.m$variable) / 100 # as it is percent divergence

# T = K / (2r), r = 8.22e-9 substitutions/site/year (Kagale et al. 2014); age in million years
r <- 8.22e-9
rep_table.m$age <- rep_table.m$distance / (2 * r) / 1e6


# options(scipen = 999)

# remove helitrons as EDTA is not able to annotate them properly (https://github.com/oushujun/EDTA/wiki/Making-sense-of-EDTA-usage-and-outputs---Q&A)
rep_table.m <- rep_table.m %>% filter(fam != "DNA/Helitron")

ggplot(rep_table.m, aes(fill = fam, x = distance, weight = value / 1000000)) +
  geom_bar() +
  cowplot::theme_cowplot() +
  scale_fill_manual(values = fam_colors) +
  xlab("Distance") +
  ylab("Sequence (Mbp)") +
  theme(axis.text.x = element_text(angle = 90, vjust = 1, size = 9, hjust = 1), plot.title = element_text(hjust = 0.5))

dir.create("results/TE_annotation/plots", showWarnings = FALSE, recursive = TRUE)
ggsave(filename = "results/TE_annotation/plots/TE_landscape_divergence.pdf", width = 10, height = 5, useDingbats = F)

# Same landscape on an approximate insertion-age axis (one 1% bin = 0.01 / (2r) My)
ggplot(rep_table.m, aes(fill = fam, x = age, weight = value / 1000000)) +
  geom_histogram(binwidth = 0.01 / (2 * r) / 1e6) +
  cowplot::theme_cowplot() +
  scale_fill_manual(values = fam_colors) +
  xlab("Approximate insertion age (My)") +
  ylab("Sequence (Mbp)")

ggsave(filename = "results/TE_annotation/plots/TE_landscape_age.pdf", width = 10, height = 5, useDingbats = F)



# Why is it important to have this plot in Mbp instead of counts?
# Hint:
# Consider a scenario where there is a lot of small fragments of TEs due to nested insertions and deletions.
# How would that affect the plot if you used counts instead of Mbp?
#
