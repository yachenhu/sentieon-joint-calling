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


if config["bqsr"]["enable"]:

    rule get_known_variation:
        """Download known variation VCF from Ensembl (cached)."""
        input:
            fai="resources/genome.fasta.fai",
        output:
            vcf="resources/variation.vcf.gz",
        log:
            "logs/get_known_variation.log",
        params:
            species=config["ref"]["species"],
            build=config["ref"]["build"],
            release=config["ref"]["release"],
            type="all",
        cache: True
        wrapper:
            "v4.3.0/bio/reference/ensembl-variation"


    rule remove_iupac_codes:
        """Remove IUPAC ambiguity codes that break BQSR."""
        input:
            "resources/variation.vcf.gz",
        output:
            "resources/variation.noiupac.vcf.gz",
        log:
            "logs/remove_iupac_codes.log",
        conda:
            "../envs/rbt.yaml"
        cache: True
        shell:
            "rbt vcf-fix-iupac-alleles < {input} | bcftools view -Oz > {output}"


    rule tabix_known_variants:
        """Index the IUPAC-corrected variation VCF."""
        input:
            "resources/variation.noiupac.vcf.gz",
        output:
            "resources/variation.noiupac.vcf.gz.tbi",
        log:
            "logs/tabix_known_variants.log",
        params:
            "-p vcf",
        cache: True
        wrapper:
            "v4.3.0/bio/tabix/index"
