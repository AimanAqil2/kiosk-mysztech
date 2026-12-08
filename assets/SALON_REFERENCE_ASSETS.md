# Salon visual references

**Reviewed:** 3 December 2026 · Retained assets for deferred Services work.
Services currently displays **Coming soon** in the normal app. These references
are used by retained screens/previews and regression tests, not a released
customer booking flow. See the [current scope](../../MYSZTECH_Kiosk_SRS.md).

Generated with the built-in image-generation tool for the local MYSZTECH design demo. These are AI-generated illustrative examples, not real customer photos, guaranteed outcomes, medical advice, or an official hair-length measurement standard. All photos show adults. Captions and prices are live Flutter widgets; there is no baked-in pricing or branding.

Bundled under `assets/images/`: `salon-women-reference.png`, `salon-barber-reference.png`, `salon-treatments-reference.png`, `salon-length-reference.png`. The first three boards contain three columns and two rows; the length board contains three columns and one row. `SalonReference` maps service IDs and length names to panels. Flutter clips the source boards at render time; original PNGs are not edited. Images work offline.

Each existing style's demo price remains staff-editable. New options also use illustrative demo prices. Confirm the desired result, hair length, suitability and actual price with the stylist.

## Generation prompt set

### women

Use case: photorealistic-natural. Asset type: ONE salon hairstyle comparison lookbook atlas for an offline kiosk app. Generate a landscape 1536 by 1024 pixel image divided precisely into THREE equal columns and TWO equal rows, six edge-to-edge square photographs with no gutters, no frames, no text, no logos, no watermark. Each tile is an independent studio hair reference with consistent soft beige backdrop and warm natural lighting. Adults only in plain salon capes, no recognizable celebrities, hair fully in frame with margin, natural dark brown hair and realistic strands. The tiles in exact reading order are: TOP LEFT a woman's WOLF CUT with choppy shaggy crown layers and wispy fringe, three-quarter side/back view; TOP CENTER a woman's BUTTERFLY CUT with long flowing hair and voluminous outward-swept face-framing layers, three-quarter side view; TOP RIGHT a woman's blunt chin-length BOB CUT, side view; BOTTOM LEFT a woman's long LAYERED CUT with clear graduated lengths, rear three-quarter view; BOTTOM CENTER a woman's short PIXIE CUT exposing neck and ears, side view; BOTTOM RIGHT a woman's classic shoulder-length smooth haircut, rear three-quarter view. Keep each hairstyle clearly distinguishable. Editorial photographic examples, not before-and-after claims. No lettering anywhere.

### barber

Use case: photorealistic-natural. Asset type: ONE barber haircut comparison lookbook atlas for an offline kiosk app. Landscape 1536 by 1024 pixels, exactly THREE equal columns and TWO equal rows of edge-to-edge square photographs. NO gutters, NO borders, NO text, logos or watermark. Consistent soft beige studio background, warm natural light, adults wearing simple salon capes, natural dark hair, full head and hair in each square with safe margin. Photograph each haircut primarily from the side/rear three-quarter viewpoint so the sides, ear and nape are visible; realistic barber hair textures. Exact tile order: TOP LEFT LOW FADE with a subtle low transition just above the ear; TOP CENTER MID FADE with transition at middle sides; TOP RIGHT SKIN FADE with a smooth bald-to-hair blend and textured top; BOTTOM LEFT MODERN MULLET with shorter sides and visibly longer hair at the back/nape; BOTTOM CENTER BURST FADE with a distinct semicircular fade around the ear and length retained at the back; BOTTOM RIGHT TAPER FADE with localized gradual taper at sideburns and nape rather than an all-over high fade. Distinct synthetic adult people, no celebrities, no symbols or lettering. Haircut references only.

### treatments

Use case: photorealistic-natural. Asset type: ONE salon care and styling reference lookbook atlas for an offline kiosk app. Landscape 1536 by 1024 pixels, THREE equal columns and TWO equal rows, exactly six edge-to-edge square photos with NO gutters, borders, text, watermarks or branding. Warm beige professional salon setting, close editorial compositions showing hair and the relevant process, adults only wearing salon capes, realistic hands/tools, no medical claims. Exact tile order: TOP LEFT glossy straight long dark hair after a keratin-style smoothing service, rear view, NO before/after split; TOP CENTER gentle hair washing at a salon shampoo basin; TOP RIGHT conditioning hair treatment being applied with a brush to sectioned hair; BOTTOM LEFT gentle scalp massage with hands on hair, no exposed injuries; BOTTOM CENTER finished soft waves/curls on long dark hair, rear view representing perm/texture; BOTTOM RIGHT elegant braided updo with hair pinned neatly, rear view for occasion styling. No bottles with readable labels, no writing, no claims of guaranteed results.

### length

Use case: scientific-educational. Asset type: ONE simple photographic HAIR LENGTH comparison atlas for an offline salon kiosk app. Landscape 1536 by 1024 pixels with THREE exactly equal full-height vertical panels, NO gaps or borders. Three consistent rear-view studio photos of an adult woman in a plain light salon cape, from top of head down to mid back or waist, same camera distance and shoulder height, neutral warm beige background, dark straight natural hair, no celebrities. LEFT panel: SHORT hair ending at chin/above shoulders with the nape and shoulders visible. CENTER panel: MEDIUM hair ending at shoulder/collarbone level, visibly longer than left. RIGHT panel: LONG hair ending at mid-back below shoulder blades, visibly longer than center. The whole hair length must be fully visible inside each panel with head and lower ends not cropped. This is a visual comparison only, not an exact measurement standard. No text, no labels, no ruler, no logos, no watermark; app will draw live captions.

