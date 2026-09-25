# Related work — where `fuse-ai` sits, honestly

*Last reviewed: 2026-07-30. If this file is more than ~3 months old, assume it is
stale: this area moves fast.*

We keep this file because a library that claims novelty without checking the
literature is not worth trusting. Here is what else exists, what it does better,
and what we think is left for us.

## The thesis is not ours alone

`fuse-ai`'s core claim — *risk accumulates along a trajectory, and a detector with
temporal memory catches agentic failures that per-turn detectors miss* — is
**convergent with several independent 2026 results.** We did not know this when we
built it. We do now, and we would rather say so than be found out:

| Work | What it shows |
|:--|:--|
| [Latent Adversarial Detection (arXiv 2604.28129)](https://arxiv.org/abs/2604.28129) | Monitors activation drift, cumulative path length and acceleration across turns. Cites CUSUM (Page, 1954) with the same optimality argument we do. 93.8% on held-out synthetic; AUROC 0.88–0.91 on LMSYS. Also runs a closed-loop adaptive attacker and publishes the evasion-cost curve. |
| [Stateful Guardrails for Multi-Turn LLM Systems (arXiv 2607.19361)](https://arxiv.org/abs/2607.19361) | Names the problem *Conversational Risk Accumulation*. Session-layer framework with drift, sensitivity-weighted accumulation and compliance gradient; trains with family-adversarial objectives explicitly to remove **length and topic-coverage confounds**. |
| [Caught in the Act(ivation) (arXiv 2606.04141)](https://arxiv.org/html/2606.04141) | Treats multi-turn exfiltration as cumulative information flow with a per-conversation "leakage budget". Structurally, a fuse. |
| [TRACES (arXiv 2605.27690)](https://arxiv.org/html/2605.27690v1) | Trajectory-state modelling for proactive auditing of multi-turn agents. |
| [NeuroFilter (arXiv 2601.14660)](https://arxiv.org/pdf/2601.14660) | Activation guardrails for agents; extends single-turn probing to trajectory-level signals. |

**Conclusion we draw:** the science of temporal accumulation is established and
not ours to claim. Anyone citing `fuse-ai` as the origin of that idea should cite
the papers above instead.

## What we think is still missing, and why we shipped anyway

The works above are **research artefacts**. What we could not find is a
**shipped, sensor-agnostic, calibrated library** that a practitioner can
`pip install` and put in front of any detector. Specifically:

1. **Sensor-agnostic by contract.** `fuse-ai` never sees prompts, responses or
   model internals — only a scalar per turn. Any detector plugs in: Llama Guard,
   LlamaFirewall, a latent probe, a regex, a webhook. Most published systems are
   coupled to a specific signal, and probes in particular **do not transfer across
   model architectures** (LAD, §Model Generalization), which makes them hard to
   ship as a general-purpose layer.
2. **Calibration as a first-class step.** `QuantileNormalizer` + `calibrate_threshold`
   target an explicit FPR, and `select_best_statistic` picks the statistic from
   *your* validation data rather than from our preference. We default to CUSUM
   because the data said so, not because we like it.
3. **Sequential guarantees rather than only AUROC.** CUSUM's contract is about
   detection delay at a given false-alarm rate. For an operator, "one false alarm
   per N hours of traffic" is a more useful promise than a ranking metric.
4. **An auditable artefact by default**, not as an afterthought.

None of these are scientific novelties. They are engineering positions, and they
are the only ones we claim.

## Known limits (read before adopting)

- **We do not detect anything.** `fuse-ai` is only as good as the sensor you feed
  it. A bad sensor accumulated over time is still a bad sensor. See
  [`ANEXO_DEGENERACION_LLAMAGUARD.md`](ANEXO_DEGENERACION_LLAMAGUARD.md).
- **Class imbalance hurts.** Related work reports AUROC 0.88–0.91 with PR-AUC
  0.38–0.44 at ~5% positives. Expect the same shape: good ranking, painful
  operating point. Calibrate against *your* traffic.
- **Adaptive adversaries are not solved.** [Obfuscated Activations
  (arXiv 2412.09565, ICLR 2026)](https://arxiv.org/abs/2412.09565) drives probe
  recall from 100% to 0% while keeping a 90% jailbreak rate. If your sensor is a
  latent probe, this is your ceiling, and no amount of accumulation on top fixes a
  sensor that has been zeroed out. Whether accumulation raises the *cost* of that
  attack is, as far as we know, untested.
- **Out-of-distribution degradation is the norm**, not the exception, across every
  system in this space including ours.

## Regulatory context, corrected

Earlier versions of this project pitched EU AI Act Art. 72 post-market monitoring
as a near-term compliance driver. **That is no longer accurate.** The Digital
Omnibus, approved in June 2026, moved Annex III high-risk obligations from
2 August 2026 to **2 December 2027**. Art. 50 transparency obligations and GPAI
penalties still activate on 2 August 2026.

We mention this because the honest framing is *"useful for the monitoring file you
will eventually need"*, not *"you must buy this before the deadline"*.

## How to check us

Everything above is a claim about the literature made from abstracts and search
results, not from full readings of every paper. If you find we have
mischaracterised a work, open an issue — we will correct it and credit you.
