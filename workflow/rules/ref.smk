"""Reference genome: download from Ensembl and index with samtools."""


rule get_genome:
    """Download genome FASTA from Ensembl (cached after first download)."""
    output:
        "resources/genome.fasta",
    log:
        "logs/get_genome.log",
    params:
        species=config["ref"]["species"],
        datatype="dna",
        build=config["ref"]["build"],
        release=config["ref"]["release"],
    cache: True
    wrapper:
        "v4.3.0/bio/reference/ensembl-sequence"


checkpoint genome_faidx:
    """Index the reference genome with samtools faidx."""
    input:
        "resources/genome.fasta",
    output:
        "resources/genome.fasta.fai",
    log:
        "logs/genome_faidx.log",
    cache: True
    wrapper:
        "v4.3.0/bio/samtools/faidx"


rule genome_dict:
    """Create sequence dictionary for the reference genome."""
    input:
        "resources/genome.fasta",
    output:
        "resources/genome.dict",
    log:
        "logs/genome_dict.log",
    conda:
        "../envs/samtools.yaml"
    cache: True
    shell:
        "samtools dict {input} > {output} 2> {log}"


