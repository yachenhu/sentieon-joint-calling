rule sentieon_gvcftyper:
    """Joint genotyping: combine per-sample gVCFs into a multi-sample VCF."""
    input:
        gvcfs=expand("results/{sample}/{sample}.g.vcf.gz", sample=samples.index),
        tbis=expand("results/{sample}/{sample}.g.vcf.gz.tbi", sample=samples.index),
        ref=config["ref"]["genome"],
        fai=config["ref"]["genome"] + ".fai",
    output:
        vcf=temp("results/joint/joint.vcf.gz"),
        tbi=temp("results/joint/joint.vcf.gz.tbi"),
    params:
        license=config["sentieon"]["license"],
    threads: 32
    log:
        "logs/sentieon_gvcftyper/joint.log",
    benchmark:
        "benchmarks/sentieon_gvcftyper/joint.txt",
    conda:
        "../envs/sentieon.yaml"
    shell:
        "mkdir -p results/joint && "
        "export SENTIEON_LICENSE={params.license} && "
        "sentieon driver -t {threads} -r {input.ref} "
        "--algo GVCFtyper "
        "{output.vcf} {input.gvcfs} "
        "> {log} 2>&1"


def _get_filter_expr(vartype):
    if vartype == "snps":
        return (
            "QD < 2.0 || QUAL < 30.0 || SOR > 3.0 || FS > 60.0 || "
            "MQ < 40.0 || MQRankSum < -12.5 || ReadPosRankSum < -8.0"
        )
    else:
        return "QD < 2.0 || QUAL < 30.0 || FS > 200.0 || ReadPosRankSum < -20.0"


rule bcftools_split:
    """Split joint VCF into SNPs-only and INDELs-only VCFs."""
    input:
        vcf="results/joint/joint.vcf.gz",
    output:
        vcf=temp("results/joint/joint.{vartype}.vcf.gz"),
        tbi=temp("results/joint/joint.{vartype}.vcf.gz.tbi"),
    threads: 4
    log:
        "logs/bcftools_split/{vartype}.log",
    benchmark:
        "benchmarks/bcftools_split/{vartype}.txt",
    conda:
        "../envs/samtools.yaml"
    params:
        view_type=lambda w: "-v snps" if w.vartype == "snps" else "-v indels",
    shell:
        "bcftools view {params.view_type} --threads {threads} -Oz -o {output.vcf} {input.vcf} 2> {log} && "
        "tabix -p vcf {output.vcf}"


rule bcftools_filter:
    """Tag filtered SNPs or INDELs (soft-filter, keeps all variants)."""
    input:
        vcf="results/joint/joint.{vartype}.vcf.gz",
        tbi="results/joint/joint.{vartype}.vcf.gz.tbi",
    output:
        vcf=temp("results/joint/joint.{vartype}.tagged.vcf.gz"),
        tbi=temp("results/joint/joint.{vartype}.tagged.vcf.gz.tbi"),
    params:
        expr=lambda w: _get_filter_expr(w.vartype),
        tag=lambda w: "SnpFilter" if w.vartype == "snps" else "IndelFilter",
    threads: 4
    log:
        "logs/bcftools_filter/{vartype}.log",
    benchmark:
        "benchmarks/bcftools_filter/{vartype}.txt",
    conda:
        "../envs/samtools.yaml"
    shell:
        "bcftools filter -e '{params.expr}' -s {params.tag} "
        "--threads {threads} -Oz -o {output.vcf} {input.vcf} 2> {log} && "
        "tabix -p vcf -f {output.vcf}"


rule bcftools_concat:
    """Concatenate tagged SNPs and INDELs into a single annotated VCF."""
    input:
        vcfs=expand(
            "results/joint/joint.{vartype}.tagged.vcf.gz",
            vartype=["snps", "indels"],
        ),
        tbis=expand(
            "results/joint/joint.{vartype}.tagged.vcf.gz.tbi",
            vartype=["snps", "indels"],
        ),
    output:
        vcf="results/joint/joint.tagged.vcf.gz",
        tbi="results/joint/joint.tagged.vcf.gz.tbi",
    threads: 4
    log:
        "logs/bcftools_concat/joint.log",
    benchmark:
        "benchmarks/bcftools_concat/joint.txt",
    conda:
        "../envs/samtools.yaml"
    shell:
        "bcftools concat -a --threads {threads} -Oz -o {output.vcf} {input.vcfs} 2> {log} && "
        "tabix -p vcf -f {output.vcf}"


rule bcftools_pass:
    """Extract PASS variants from the tagged VCF."""
    input:
        vcf="results/joint/joint.tagged.vcf.gz",
        tbi="results/joint/joint.tagged.vcf.gz.tbi",
    output:
        vcf="results/joint/joint.filtered.vcf.gz",
        tbi="results/joint/joint.filtered.vcf.gz.tbi",
    threads: 4
    log:
        "logs/bcftools_pass/joint.log",
    benchmark:
        "benchmarks/bcftools_pass/joint.txt",
    conda:
        "../envs/samtools.yaml"
    shell:
        "bcftools view -f PASS --threads {threads} -Oz -o {output.vcf} {input.vcf} 2> {log} && "
        "tabix -p vcf -f {output.vcf}"
