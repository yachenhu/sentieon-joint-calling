rule sentieon_haplotyper:
    input:
        cram=lambda w: samples.loc[w.sample, "cram"],
        crai=lambda w: samples.loc[w.sample, "cram"] + ".crai",
        ref=config["ref"]["genome"],
        fai=config["ref"]["genome"] + ".fai",
    output:
        gvcf="results/{sample}/{sample}.g.vcf.gz",
        tbi="results/{sample}/{sample}.g.vcf.gz.tbi",
    params:
        license=config["sentieon"]["license"],
        extra=config["haplotyper"]["extra"],
    threads: 32
    log:
        "logs/sentieon_haplotyper/{sample}.log",
    benchmark:
        "benchmarks/sentieon_haplotyper/{sample}.txt",
    conda:
        "../envs/sentieon.yaml"
    shell:
        "mkdir -p results/{wildcards.sample} && "
        "export SENTIEON_LICENSE={params.license} && "
        "sentieon driver -t {threads} -r {input.ref} "
        "-i {input.cram} "
        "--algo Haplotyper --emit_mode gvcf {params.extra} "
        "{output.gvcf} > {log} 2>&1"
