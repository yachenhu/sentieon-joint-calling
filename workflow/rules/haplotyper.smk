if config["bqsr"]["enable"]:

    rule sentieon_qualcal:
        input:
            cram=lambda w: samples.loc[w.sample, "cram"],
            crai=lambda w: samples.loc[w.sample, "cram"] + ".crai",
            ref=config["ref"]["genome"],
            fai=config["ref"]["genome"] + ".fai",
            known=config["bqsr"]["known_sites"],
            known_tbi=config["bqsr"]["known_sites"] + ".tbi",
        output:
            recal=temp("results/{sample}/{sample}.recal.table"),
        params:
            license=config["sentieon"]["license"],
        threads: 32
        log:
            "logs/sentieon_qualcal/{sample}.log",
        benchmark:
            "benchmarks/sentieon_qualcal/{sample}.txt",
        conda:
            "../envs/sentieon.yaml"
        shell:
            "export SENTIEON_LICENSE={params.license} && "
            "sentieon driver -t {threads} -r {input.ref} "
            "-i {input.cram} "
            "--algo QualCal -k {input.known} "
            "{output.recal} > {log} 2>&1"


rule sentieon_haplotyper:
    input:
        cram=lambda w: samples.loc[w.sample, "cram"],
        crai=lambda w: samples.loc[w.sample, "cram"] + ".crai",
        ref=config["ref"]["genome"],
        fai=config["ref"]["genome"] + ".fai",
        recal=(
            lambda w: f"results/{w.sample}/{w.sample}.recal.table"
            if config["bqsr"]["enable"]
            else []
        ),
    output:
        gvcf="results/{sample}/{sample}.g.vcf.gz",
        tbi="results/{sample}/{sample}.g.vcf.gz.tbi",
    params:
        license=config["sentieon"]["license"],
        extra=config["haplotyper"]["extra"],
        bqsr=lambda w, input: f"-q {input.recal}" if input.get("recal") else "",
    threads: 32
    log:
        "logs/sentieon_haplotyper/{sample}.log",
    benchmark:
        "benchmarks/sentieon_haplotyper/{sample}.txt",
    conda:
        "../envs/sentieon.yaml"
    shell:
        "export SENTIEON_LICENSE={params.license} && "
        "sentieon driver -t {threads} -r {input.ref} "
        "-i {input.cram} {params.bqsr} "
        "--algo Haplotyper --emit_mode gvcf {params.extra} "
        "{output.gvcf} > {log} 2>&1"
