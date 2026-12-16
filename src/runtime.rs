//! Pure design table for the regenerated `mes` subset.
//!
//! Asset licence (gate, 2026-12-16): upstream `COPYING.md` (tag
//! `2.1.1-1.21`) LGPL-3.0-licences everything except `.nbt` structure
//! files, which are All Rights Reserved. This port therefore ships **no
//! jar-derived bytes**: the one structure below is an original procedural
//! design (see `tools/gen_assets.py`), and this module pins its exact
//! block census so any drift fails a unit test.

/// The regenerated subset: one structure id.
pub const STRUCTURES: &[&str] = &["astral_meteorite"];
/// Template size `[x, y, z]` of [`design_blocks`].
pub const TEMPLATE_SIZE: [i32; 3] = [9, 6, 9];
/// Exact design census.
pub const DESIGN_GILDED_BLACKSTONE: usize = 116;
pub const DESIGN_CRYING_OBSIDIAN: usize = 9;
pub const DESIGN_CHESTS: usize = 1;
/// Loot table the chest names.
pub const LOOT_TABLE: &str = "mes:astral_meteorite_treasure";
/// Pool location of the generated template.
pub const TEMPLATE_LOC: &str = "mes:astral_meteorite";
/// Start pool of the generated structure definition.
pub const START_POOL: &str = "mes:astral_meteorite_start_pool";

/// One block of the design.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DesignBlock {
    GildedBlackstone,
    CryingObsidian,
    Chest,
}

impl DesignBlock {
    /// Vanilla id of this design block.
    #[must_use]
    pub fn id(self) -> &'static str {
        match self {
            Self::GildedBlackstone => "minecraft:gilded_blackstone",
            Self::CryingObsidian => "minecraft:crying_obsidian",
            Self::Chest => "minecraft:chest",
        }
    }
}

/// Whether `id` is in the regenerated subset. Unknown ids are refused.
#[must_use]
pub fn carried_structure(id: &str) -> bool {
    STRUCTURES.contains(&id)
}

/// The design blocks as `((x, y, z), block)` in template coordinates.
#[must_use]
pub fn design_blocks() -> Vec<((i32, i32, i32), DesignBlock)> {
    // Original meteorite design (not derived from any jar template): an
    // ellipsoid shell centred at (4, 2, 4) with radii (4, 2, 4); the inner
    // core (normalised distance <= 0.4) is crying obsidian, the rest of the
    // shell is gilded blackstone, and one loot chest sits on top centre.
    let mut blocks = Vec::new();
    for x in 0..TEMPLATE_SIZE[0] {
        for y in 0..TEMPLATE_SIZE[1] {
            for z in 0..TEMPLATE_SIZE[2] {
                let dx = f64::from(x - 4) / 4.0;
                let dy = f64::from(y - 2) / 2.0;
                let dz = f64::from(z - 4) / 4.0;
                let d = dx * dx + dy * dy + dz * dz;
                if d <= 1.0 {
                    let block = if d <= 0.16 {
                        DesignBlock::CryingObsidian
                    } else {
                        DesignBlock::GildedBlackstone
                    };
                    blocks.push(((x, y, z), block));
                }
            }
        }
    }
    blocks.push(((4, 5, 4), DesignBlock::Chest));
    blocks
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn subset_is_exactly_one_structure() {
        assert_eq!(STRUCTURES, &["astral_meteorite"]);
        assert!(carried_structure("astral_meteorite"));
        assert!(!carried_structure("mega_ship"), "not in regenerated subset");
        assert!(
            !carried_structure("mes:astral_meteorite"),
            "ids are bare paths here"
        );
        assert!(!carried_structure("not_a_structure"));
    }

    #[test]
    fn design_census_is_exact() {
        let blocks = design_blocks();
        let count = |want: DesignBlock| blocks.iter().filter(|(_, b)| *b == want).count();
        assert_eq!(
            count(DesignBlock::GildedBlackstone),
            DESIGN_GILDED_BLACKSTONE
        );
        assert_eq!(count(DesignBlock::CryingObsidian), DESIGN_CRYING_OBSIDIAN);
        assert_eq!(count(DesignBlock::Chest), DESIGN_CHESTS);
        assert_eq!(blocks.len(), 126, "116 + 9 + 1");
    }

    #[test]
    fn design_fits_template_and_chest_sits_on_top() {
        let blocks = design_blocks();
        for ((x, y, z), _) in &blocks {
            assert!((0..TEMPLATE_SIZE[0]).contains(x), "x={x}");
            assert!((0..TEMPLATE_SIZE[1]).contains(y), "y={y}");
            assert!((0..TEMPLATE_SIZE[2]).contains(z), "z={z}");
        }
        assert!(
            blocks.contains(&((4, 5, 4), DesignBlock::Chest)),
            "chest at top centre"
        );
        assert!(
            blocks.contains(&((4, 4, 4), DesignBlock::GildedBlackstone)),
            "chest sits on the meteorite top"
        );
        // No two blocks share a cell.
        let mut cells: Vec<(i32, i32, i32)> = blocks.iter().map(|(p, _)| *p).collect();
        cells.sort_unstable();
        cells.dedup();
        assert_eq!(cells.len(), blocks.len(), "duplicate design cell");
    }

    #[test]
    fn ids_are_the_generated_names() {
        assert_eq!(LOOT_TABLE, "mes:astral_meteorite_treasure");
        assert_eq!(TEMPLATE_LOC, "mes:astral_meteorite");
        assert_eq!(START_POOL, "mes:astral_meteorite_start_pool");
        assert_eq!(DesignBlock::Chest.id(), "minecraft:chest");
    }
}
