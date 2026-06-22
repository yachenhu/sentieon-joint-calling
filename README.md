# cram-to-gvcf

CRAM → gVCF pipeline built with **Snakemake** and **Sentieon**.

Takes deduplicated CRAM files (e.g. from `fastq-to-cram`), optionally runs BQSR,
and generates per-sample gVCFs using Sentieon Haplotyper.

## Quick start

```bash
# 1. Edit config/samples.tsv — list your samples and CRAM paths
# 2. Edit config/config.yaml — set species and sentieon license
# 3. Run (--wrapper-prefix required for Ensembl reference download)
snakemake --cores 32 --use-conda --wrapper-prefix <your-wrapper-prefix>
```

The reference genome is auto-downloaded from Ensembl on first run and cached.
When BQSR is enabled, known variation sites are also auto-downloaded from Ensembl
(`--cache` enables reuse across runs).

## Input

**`config/samples.tsv`** — one row per sample:

| column | required | description |
|--------|----------|-------------|
| sample | yes | Sample name |
| cram   | yes | Path to deduplicated CRAM file (`.crai` expected alongside) |

## Output

```
results/
└── {sample}/
    ├── {sample}.g.vcf.gz          # Sample-level gVCF
    └── {sample}.g.vcf.gz.tbi      # Index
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

bqsr:
  enable: false
  known_sites: resources/variation.noiupac.vcf.gz   # auto-downloaded from Ensembl

haplotyper:
  extra: "--emit_conf=30 --call_conf=30"
```

## Pipeline steps

| step | rule | tool |
|------|------|------|
| Reference download | `get_genome` | Ensembl wrapper (cached) |
| Reference indexing | `genome_faidx`, `genome_dict` | samtools (cached) |
| Known-sites download | `get_known_variation`, `remove_iupac_codes`, `tabix_known_variants` | Ensembl + rbt (cached, BQSR only) |
| BQSR | `sentieon_qualcal` | Sentieon QualCal (optional) |
| Variant calling | `sentieon_haplotyper` | Sentieon Haplotyper (GVCF mode) |

## Requirements

- Snakemake ≥ 8
- Sentieon (auto-installed via conda)
- Sentieon license server
- Snakemake wrappers (for reference download) — provide via `--wrapper-prefix`
