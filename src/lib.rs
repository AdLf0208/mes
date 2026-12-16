//! `mes` — Moog's End Structures for Horizon (regenerated subset).
//!
//! Slice 1 ships one original, procedurally generated End structure
//! (`mes:astral_meteorite`); upstream `.nbt` templates are All Rights
//! Reserved, so no jar byte is carried (see `LICENSE-NOTICE.md` and
//! `tools/gen_assets.py`). The design census lives in [`runtime`]; the
//! hooks impl is empty because slice 1 is worldgen data only.

pub mod runtime;

use mod_api::{self, Hooks};

#[derive(Default)]
struct Mod;

#[mod_api::horizon_mod]
impl Hooks for Mod {}
