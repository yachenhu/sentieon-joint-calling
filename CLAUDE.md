# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Snakemake pipeline that converts deduplicated CRAM files to per-sample gVCFs using Sentieon Haplotyper. Optionally runs BQSR with Sentieon QualCal before variant calling.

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

`--wrapper-prefix` is required for the Ensembl reference download wrappers (`get_genome`, `get_known_variation`). The `--use-conda` flag auto-creates conda environments from the YAML files in `workflow/envs/`.

## Architecture

```
config/
  config.yaml          # Pipeline configuration (species, build, BQSR toggle, Sentieon license)
  samples.tsv          # Tab-separated: sample name → CRAM path
workflow/
  Snakefile            # Entry point — wires config, rules, and target outputs
  rules/
    common.smk         # Loads samples.tsv into a pandas DataFrame; sets wildcard constraints
    ref.smk            # Reference genome download (Ensembl), indexing (samtools faidx/dict),
                       #   and optional known-sites download + IUPAC cleanup (BQSR-only)
    haplotyper.smk     # sentieon_qualcal (BQSR, conditional) and sentieon_haplotyper (GVCF calling)
  envs/
    sentieon.yaml      # sentieon=202503
    samtools.yaml      # samtools=1.21
    rbt.yaml           # rust-bio-tools + bcftools (IUPAC code removal)
```

### Data flow

1. `get_genome` → `genome_faidx` + `genome_dict`: Downloads reference FASTA from Ensembl and indexes it. These steps use `cache: True` to skip re-download on subsequent runs.

2. **BQSR path** (only when `config["bqsr"]["enable"]` is true):
   `get_known_variation` → `remove_iupac_codes` → `tabix_known_variants` → `sentieon_qualcal` (produces per-sample recalibration tables)

3. `sentieon_haplotyper`: Calls variants in GVCF mode. If BQSR is enabled, the recalibration table from step 2 is passed via `-q`; otherwise BQSR is skipped.

### Key design decisions

- **Sample-driven**: `common.smk` reads `config/samples.tsv` into a pandas DataFrame. All per-sample rules use `lambda w: samples.loc[w.sample, "cram"]` to resolve inputs from wildcards.
- **Conditional BQSR**: `haplotyper.smk` checks `config["bqsr"]["enable"]` at parse time to conditionally define `sentieon_qualcal` and inject the `recal` input into `sentieon_haplotyper`.
- **Reference caching**: Reference download/indexing rules use `cache: True`, meaning their outputs persist across pipeline runs. Delete `resources/` to force re-download.
- **Sentieon license**: Passed via the `SENTIEON_LICENSE` environment variable; configured in `config.yaml` under `sentieon.license`.
- **Wrapper versioning**: Ensembl wrappers are pinned to `v4.3.0/bio/reference/ensembl-*`.
- **Thread count**: Both Sentieon rules default to 32 threads. Adjust via `--cores` or individual rule `threads:` directives.
