Humanoids (humans and the races built on them, goblins, troll) - FBX + PNG
==========================================================================

The raw files behind the Unity package. Be warned: the humans are a character-creator
system more than a set of finished models. Faces, body builds, hair and garments are assembled
and coloured at run time by C# scripts and custom shaders in the Unity package. These files
are usable in other engines, but you will have to rebuild that part yourself.
Unity users: use Humanoids_Unity.unitypackage instead.

Humans/
- Models/Human_Body.fbx    skeleton (131 bones including helper bones for cloth and wings,
                           Unreal-style names; maps to Unity Humanoid) plus body and head at three
                           LODs. Face blend shapes (51 sliders, sex, age, weight, muscle,
                           ancestry, correctives) and body keys.
- Models/Human_HairCards.fbx  strand-card hair, beards and brows: the styles the Unity package uses.
- Models/Human_Hair.fbx    the older solid hair, beards and brows, plus orc tusks and horns.
                           Both hair files have LOD versions and the same face blend shapes, so
                           they follow the face.
- Models/Human_Cloth_*.fbx garments, one file per family: Clothes, Leather, PaddedMail, Cloak, Robes,
                           Plate, Gothic, Ornate, BlackKnight, Orc, Elven, Rags, Undead, Elemental
                           and Wings. Garments are built per body build (Slim, Strong, Heavy, Orc,
                           Undead, Ghoul, Imp, Dwarf; male and female) as an exact fit, at three LODs.
- Textures/                masks, not colour maps: the skin, eye and hair shaders colour them per
                           character (skin tone, lips, blush, freckles, stubble, age lines, brows).
                           T_Cloth_* and T_Plate_* are tiling detail textures.
                           T_Plate_Ornament is a vertical strip of 512 px pattern slices.
- Data/human_face_config.json   sliders, styles, colour palettes, body builds and race presets
                                (orc, elf, dwarf, giant, demon, imp, angel, earth elemental,
                                zombie, skeleton, ghoul, lich)
- Data/human_rig.json      per body key, the bone offsets that go with it. The blend shapes are
                           stored as residuals over these offsets, so outside Unity a body build
                           only looks right if you move the bones too. The neutral body works as-is.
- Animation/Clips/Human@Idle.fbx  one Humanoid idle. No other animations are included: use any
                           Humanoid animation pack.

Goblins/
- Models/Goblin.fbx        body (3.6k tris) with skinned outfits (loincloth, harness, wraps, chief's
                           mantle, shaman's cloak). Unity-Humanoid skeleton (52 deform bones) with
                           socket bones for props. Blend shapes: Fat, Skinny, EarsDroop, EarTornL/R.
- Models/Props/*.fbx       29 props built in their socket's space (origin = attach point): weapons,
                           shields, helmets, bow, quiver, staff, banner, trophies... A fully kitted
                           goblin is ~9k tris.
- Textures/                skin (plain, warpaint, chief, shaman) 1024x1024; gear atlas 2048x2048;
                           glow mask for the shaman's staff.
- Troll/Models/Troll.fbx   the goblin grown to 2.5 m (long arms and legs, its own proportions),
                           Unity-Humanoid. Troll/Models/Props/ has its club and hair tuft.
- Troll/Textures/          troll skin and gear.

Things to know
- Units are metres; exported for Unity (Y up, -Z forward, scale applied).
- Third-party source: the human base mesh, its shape targets and the skeleton come from MakeHuman
  via the MPFB 2 Blender add-on (CC0). Everything built on top of it (stylised face, hair, clothes,
  armour, textures, rig data) was generated for this pack.

How it was made: AI-generated. An AI coding assistant (Claude, via Claude Code) wrote the
Blender Python scripts that build everything here, directed and reviewed by a person.
One texture came from an image model: the gold filigree patterns in T_Plate_Ornament
(Flux-dev, made seamless and cut into slices by script). It is used only on the Ornate and
Black Knight plate armour.
Source: https://github.com/danielgruginski/Humans and https://github.com/danielgruginski/Goblins

Licence: CC0 1.0 (see LICENSE.txt).
