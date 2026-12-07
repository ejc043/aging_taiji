# CellChat for one donor: RNA cells labelled <celltype>|C0 or <celltype>|other
# by the community of their pseudobulk (donor__cell_type_l2__c<seurat cluster>).
# ALTRA settings: log(TPM + 1), CellChatDB v2 without non-protein signalling,
# defaults otherwise. Two runs: population.size = FALSE (per-cell signalling)
# and TRUE (weighted by group abundance).
# Averaging is set by env CC_TYPE (default triMean) and CC_TRIM (used when
# CC_TYPE = truncatedMean). CC_SAVE_RDS=0 skips the large .rds files.
suppressPackageStartupMessages({ library(data.table); library(Matrix); library(rhdf5); library(CellChat) })
args <- commandArgs(trailingOnly = TRUE); DONOR <- args[1]; OUT <- args[2]
B <- Sys.getenv("CIMA_BASE"); FIGS <- file.path(B, "figures_R_kmeans12"); D <- file.path(B, "individuals", DONOR)
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
t0 <- Sys.time()
CC_TYPE <- Sys.getenv("CC_TYPE", "triMean"); CC_TRIM <- as.numeric(Sys.getenv("CC_TRIM", "0.1"))
SAVE_RDS <- Sys.getenv("CC_SAVE_RDS", "1") != "0"
cat(sprintf("averaging: %s%s\n", CC_TYPE, if (CC_TYPE == "truncatedMean") sprintf(" (trim = %g)", CC_TRIM) else ""))

## counts (10x CSC: genes x cells)
h <- file.path(D, "rna.h5")
X <- sparseMatrix(i = as.integer(h5read(h, "matrix/indices")) + 1L, p = as.integer(h5read(h, "matrix/indptr")),
                  x = as.numeric(h5read(h, "matrix/data")), dims = as.integer(h5read(h, "matrix/shape")))
rownames(X) <- make.unique(as.character(h5read(h, "matrix/features/name")))
colnames(X) <- as.character(h5read(h, "matrix/barcodes"))

## labels
U  <- fread(file.path(D, sprintf("%s_coembed_umap_coords.csv", DONOR)))[assay == "RNA"]
CM <- fread(file.path(FIGS, "derived", "communities.csv"))[donor == DONOR]
ENR <- fread(file.path(FIGS, "derived", "age_enrichment.csv"))[call == "aged-enriched", community]
U[, sample := sprintf("%s__%s__c%s", DONOR, cell_type_l2, seurat_clusters)]
U <- merge(U, CM[, .(sample, community)], by = "sample", all.x = TRUE)
n_all <- nrow(U); U <- U[!is.na(community) & cell %in% colnames(X)]
U[, group := paste0(cell_type_l2, "|", fifelse(community %in% ENR, "C0", "other"))]
if (Sys.getenv("CC_DOWNSAMPLE", "0") == "1") {   # size-match C0 and other within each cell type
  set.seed(1); U[, side := sub("^.*\\|", "", group)]
  both <- U[, uniqueN(side) == 2, by = cell_type_l2][V1 == TRUE, cell_type_l2]
  keep <- U[!(cell_type_l2 %in% both)]
  for (k in both) { a <- U[cell_type_l2 == k & side == "C0"]; o <- U[cell_type_l2 == k & side == "other"]
    m <- min(nrow(a), nrow(o)); keep <- rbind(keep, a[sample(.N, m)], o[sample(.N, m)]) }
  U <- keep[, side := NULL]; cat("size-matched C0 and other within", length(both), "cell types\n")
}
cat(sprintf("%s: %d RNA cells, %d (%.1f%%) in retained pseudobulks, %d groups\n",
            DONOR, n_all, nrow(U), 100 * nrow(U) / n_all, uniqueN(U$group)))
fwrite(U[, .N, by = group][order(group)], file.path(OUT, sprintf("%s_group_sizes.csv", DONOR)))

X <- X[, U$cell]
lib <- colSums(X); X@x <- X@x / rep.int(lib, diff(X@p)) * 1e6; X@x <- log1p(X@x)   # log(TPM + 1)
meta <- data.frame(group = U$group, row.names = U$cell)

run <- function(pop) {
  cc <- createCellChat(object = X, meta = meta, group.by = "group")
  cc@DB <- subsetDB(CellChatDB.human)                     # v2 default: drops non-protein signalling
  cc <- subsetData(cc)
  cc <- identifyOverExpressedGenes(cc)
  cc <- identifyOverExpressedInteractions(cc)
  cc <- if (CC_TYPE == "truncatedMean") computeCommunProb(cc, type = "truncatedMean", trim = CC_TRIM, population.size = pop) else
        computeCommunProb(cc, type = CC_TYPE, population.size = pop)
  cc <- filterCommunication(cc, min.cells = 10)
  cc <- computeCommunProbPathway(cc)
  cc <- aggregateNet(cc)
  tag <- if (pop) "weighted" else "unweighted"
  if (SAVE_RDS) saveRDS(cc, file.path(OUT, sprintf("%s_cellchat_%s.rds", DONOR, tag)))
  L <- as.data.table(subsetCommunication(cc))
  L[, `:=`(donor = DONOR, mode = tag)]
  fwrite(L, file.path(OUT, sprintf("%s_LR_%s.csv", DONOR, tag)))
  for (m in c("count", "weight")) {
    M <- as.data.table(cc@net[[m]], keep.rownames = "source")
    fwrite(M, file.path(OUT, sprintf("%s_net_%s_%s.csv", DONOR, m, tag)))
  }
  cat(sprintf("  %s: %d significant L-R rows, %d pathways, total count %d, total weight %.3f\n",
              tag, nrow(L), length(cc@netP$pathways), sum(cc@net$count), sum(cc@net$weight)))
}
run(FALSE); run(TRUE)
cat(sprintf("%s done in %.1f min\n", DONOR, as.numeric(difftime(Sys.time(), t0, units = "mins"))))
