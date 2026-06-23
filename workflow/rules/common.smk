import pandas as pd

samples = pd.read_table(config["samples"], dtype=str).set_index("sample", drop=False)

wildcard_constraints:
    sample="|".join(samples.index),
    vartype=r"snps|indels",
