# sentieon-joint-calling

CRAM → joint VCF pipeline built with **Snakemake** and **Sentieon**.

Takes deduplicated CRAM files (e.g. from `fastq-to-cram`), generates per-sample
gVCFs using Sentieon Haplotyper, then joint genotyping and hard filtration
with separate SNP/INDEL thresholds.

## Quick start

```bash
# 1. Edit config/samples.tsv — list your samples and CRAM paths
# 2. Edit config/config.yaml — set species and sentieon license
# 3. Run (--wrapper-prefix required for Ensembl reference download)
snakemake --cores 32 --use-conda --wrapper-prefix <your-wrapper-prefix>
```

The reference genome is auto-downloaded from Ensembl on first run and cached.

## Input

**`config/samples.tsv`** — one row per sample:

| column | required | description |
|--------|----------|-------------|
| sample | yes | Sample name |
| cram   | yes | Path to deduplicated CRAM file (`.crai` expected alongside) |

## Output

```
results/
├── {sample}/
│   ├── {sample}.g.vcf.gz          # Sample-level gVCF
│   └── {sample}.g.vcf.gz.tbi      # Index
└── joint/
    ├── joint.vcf.gz               # Joint-called multi-sample VCF
    ├── joint.vcf.gz.tbi
    ├── joint.filtered.vcf.gz      # Hard-filtered VCF
    └── joint.filtered.vcf.gz.tbi
```

## Configuration

```yaml
# config/config.yaml

samples: config/samples.tsv

ref:
  species: gallus_gallus                    # Ensembl species (chicken / homo_sapiens / mus_musculus)
  build: bGalGal1.mat.broiler.GRCg7b        # genome build
  release: 113                              # Ensembl release
  genome: resources/genome.fasta            # local path (auto-downloaded if absent)

sentieon:
  license: <your-license-server:port>

haplotyper:
  extra: "--emit_conf=30 --call_conf=30"
```

## Pipeline steps

| step | rule | tool |
|------|------|------|
| Reference download | `get_genome` | Ensembl wrapper (cached) |
| Reference indexing | `genome_faidx`, `genome_dict` | samtools (cached) |
| Variant calling | `sentieon_haplotyper` | Sentieon Haplotyper (GVCF mode) |
| Joint genotyping | `sentieon_gvcftyper` | Sentieon GVCFtyper |
| Split SNPs/INDELs | `bcftools_split` | bcftools view |
| Variant filtration | `bcftools_filter` | bcftools filter (SNP/INDEL-specific) |
| Merge filtered | `bcftools_concat` | bcftools concat |

## Requirements

- Snakemake ≥ 8
- Sentieon (auto-installed via conda)
- Sentieon license server
- Snakemake wrappers (for reference download) — provide via `--wrapper-prefix`
