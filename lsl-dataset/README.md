# LSL dataset notebooks

Notebooks that collect LSL reference material and scripts, and turn them into training data for a small coding assistant.

| Notebook | Order | What it does |
|---|---|---|
| `LSL_Dataset_Build_v2.ipynb` | 1 | Builds the dataset from public sources |
| `LSL_Wiki_Wayback_Patch.ipynb` | 2, optional | Adds wiki pages through the Wayback Machine |
| `LSL_Dataset_QC.ipynb` | 3 | Finds near-duplicates and repeated templates |

- Replace `YOUR_KAGGLE_NAME` with your own Kaggle name.
- The QC notebook writes its own helper module, `rp_pipeline.py`, when it runs.
- The dataset itself is not included: the scripts and texts belong to their authors. Check each source's licence before you share a dataset or a model trained on it.
- The build notebook waits 2 seconds before each wiki page. Keep that pause.
