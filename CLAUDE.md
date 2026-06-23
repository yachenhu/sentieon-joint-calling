# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Snakemake pipeline that converts deduplicated CRAM files to per-sample gVCFs using Sentieon Haplotyper, followed by joint genotyping and hard filtration.

## Commands

```bash
# Full pipeline (requires Ensembl wrapper access):
snakemake --cores 32 --use-conda --wrapper-prefix <your-wrapper-prefix>

# Dry-run (see what will execute):
snakemake -n --use-conda --wrapper-prefix <your-wrapper-prefix>

# Run a single sample:
snakemake --cores 32 --use-conda --wrapper-prefix <your-wrapper-prefix> results/<sample>/<sample>.g.vcf.gz

# Force re-run of a rule (ignore cache):
snakemake --cores 32 --use-conda --wrapper-prefix <your-wrapper-prefix> -R <rule_name>
```

`--wrapper-prefix` is required for the Ensembl reference download wrapper (`get_genome`). The `--use-conda` flag auto-creates conda environments from the YAML files in `workflow/envs/`.

## Architecture

```
config/
  config.yaml          # Pipeline configuration (species, build, Sentieon license)
  samples.tsv          # Tab-separated: sample name → CRAM path
workflow/
  Snakefile            # Entry point — wires config, rules, and target outputs
  rules/
    common.smk         # Loads samples.tsv into a pandas DataFrame; sets wildcard constraints
    ref.smk            # Reference genome download (Ensembl) and indexing (samtools faidx/dict)
    haplotyper.smk     # sentieon_haplotyper — per-sample GVCF calling
    joint.smk          # sentieon_gvcftyper + bcftools_filter — joint genotyping and hard filtration
  envs/
    sentieon.yaml      # sentieon=202503
    samtools.yaml      # samtools=1.21 + bcftools
```

### Data flow

1. `get_genome` → `genome_faidx` + `genome_dict`: Downloads reference FASTA from Ensembl and indexes it. These steps use `cache: True` to skip re-download on subsequent runs.

2. `sentieon_haplotyper`: Calls variants in GVCF mode per sample.

3. `sentieon_gvcftyper` → `bcftools_filter`: Joint genotyping combines all per-sample gVCFs into a multi-sample VCF, then hard-filtered with bcftools.

### Key design decisions

- **Sample-driven**: `common.smk` reads `config/samples.tsv` into a pandas DataFrame. All per-sample rules use `lambda w: samples.loc[w.sample, "cram"]` to resolve inputs from wildcards.
- **Reference caching**: Reference download/indexing rules use `cache: True`, meaning their outputs persist across pipeline runs. Delete `resources/` to force re-download.
- **Sentieon license**: Passed via the `SENTIEON_LICENSE` environment variable; configured in `config.yaml` under `sentieon.license`.
- **Wrapper versioning**: Ensembl wrapper is pinned to `v4.3.0/bio/reference/ensembl-sequence`.
- **Thread count**: Sentieon rules default to 32 threads. Adjust via `--cores` or individual rule `threads:` directives.
- **Joint calling and filtration always-on**: GVCFtyper and bcftools_filter run automatically on all samples; no config toggle.
