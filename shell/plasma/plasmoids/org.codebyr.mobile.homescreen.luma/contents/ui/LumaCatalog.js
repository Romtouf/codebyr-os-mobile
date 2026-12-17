.pragma library
// Codebyr OS Mobile — catalogue complet du lanceur Luma Linux (32 thèmes, 18 accents,
// 24 œuvres procédurales, 24 scénarios, 12 mondes animés, 8 horloges, 10 collections d'icônes).

var THEMES = [
    { id: "EDITORIAL_COPPER", fr: "Cuivre Éditorial", en: "Editorial Copper", bg: "#0E1015", surface: "#171A22", elevated: "#212632", onBg: "#F6F2EC", onSurface: "#F2EDE6", muted: "#A29B92", accent: "#E8A87C", accentDark: "#8D5533", border: "#33F6E3D2", isLight: false },
    { id: "GRAPHITE_NIGHT", fr: "Nuit Graphite", en: "Graphite Night", bg: "#111318", surface: "#1B1F27", elevated: "#272C37", onBg: "#F2F4F8", onSurface: "#E8ECF2", muted: "#94A0B4", accent: "#94C5FF", accentDark: "#315A8C", border: "#33D8E4F8", isLight: false },
    { id: "MIDNIGHT_OLED", fr: "Noir OLED Pur", en: "Midnight OLED", bg: "#000000", surface: "#0B0B0D", elevated: "#16161B", onBg: "#FFFFFF", onSurface: "#F0F0F5", muted: "#8A8A96", accent: "#E5C16C", accentDark: "#7A6121", border: "#33FFFFFF", isLight: false },
    { id: "CINEMA_OLED_AMBER", fr: "Ambre Cinéma OLED", en: "Cinema OLED Amber", bg: "#000000", surface: "#0E0A07", elevated: "#1C140E", onBg: "#FCEFE2", onSurface: "#F3E2D0", muted: "#A88B72", accent: "#F59E0B", accentDark: "#8A4B06", border: "#3DF5B971", isLight: false },
    { id: "ARCTIC_OLED_BLUE", fr: "Glacier OLED Bleu", en: "Arctic OLED Blue", bg: "#000000", surface: "#070D14", elevated: "#101D2B", onBg: "#F0F8FF", onSurface: "#E3F2FD", muted: "#7FA3BE", accent: "#38BDF8", accentDark: "#0E5E84", border: "#3A7DD3FC", isLight: false },
    { id: "EMERALD_OLED", fr: "Émeraude OLED Pur", en: "Pure Emerald OLED", bg: "#000000", surface: "#07110D", elevated: "#0E221A", onBg: "#ECFDF5", onSurface: "#DFF9EC", muted: "#7CA894", accent: "#34D399", accentDark: "#0F6B4B", border: "#3D6EE7B7", isLight: false },
    { id: "AMETHYST_OLED", fr: "Améthyste OLED Pur", en: "Pure Amethyst OLED", bg: "#000000", surface: "#0E0815", elevated: "#1B1029", onBg: "#FAF5FF", onSurface: "#F1E6FF", muted: "#A08BB8", accent: "#C084FC", accentDark: "#6B21A8", border: "#3DD8B4FE", isLight: false },
    { id: "CRIMSON_OLED", fr: "Rubis OLED Pur", en: "Pure Ruby OLED", bg: "#000000", surface: "#14070B", elevated: "#260E15", onBg: "#FFF1F2", onSurface: "#FFE4E6", muted: "#B88891", accent: "#FB7185", accentDark: "#9F1239", border: "#3DFDA4AF", isLight: false },
    { id: "TITANIUM_PRO", fr: "Titane Naturel", en: "Natural Titanium", bg: "#141416", surface: "#1F1F23", elevated: "#2C2C31", onBg: "#F5F4F0", onSurface: "#EBE9E4", muted: "#9E9B95", accent: "#D6CFC2", accentDark: "#736D63", border: "#36E5E0D5", isLight: false },
    { id: "MIDNIGHT_INDIGO", fr: "Indigo Minuit", en: "Midnight Indigo", bg: "#090D1F", surface: "#121A38", elevated: "#1C2752", onBg: "#EEF2FF", onSurface: "#E0E7FF", muted: "#8C9BC4", accent: "#818CF8", accentDark: "#3730A3", border: "#3AA5B4FC", isLight: false },
    { id: "ART_DECO_EMERALD", fr: "Émeraude Art Déco", en: "Art Deco Emerald", bg: "#071614", surface: "#0E2521", elevated: "#163832", onBg: "#F7F2E4", onSurface: "#EEE6D2", muted: "#9BB8AE", accent: "#E5C474", accentDark: "#8C6D24", border: "#45E5C474", isLight: false },
    { id: "MATCHA_ZEN", fr: "Matcha Zen", en: "Matcha Zen", bg: "#0E1611", surface: "#18241C", elevated: "#24352A", onBg: "#F3F8F3", onSurface: "#E7F0E7", muted: "#96AE9B", accent: "#A3D9A5", accentDark: "#3F7D45", border: "#38BEE6C0", isLight: false },
    { id: "FOREST_NIGHT", fr: "Forêt Nocturne", en: "Forest Night", bg: "#0A1411", surface: "#13221D", elevated: "#1D322B", onBg: "#EFF6F1", onSurface: "#E3F0E7", muted: "#8FAEA0", accent: "#7CD4A0", accentDark: "#2B6E4A", border: "#33A7E3BE", isLight: false },
    { id: "NORDIC_AURORA", fr: "Aurore Polaire", en: "Nordic Aurora", bg: "#07161B", surface: "#0E262E", elevated: "#163842", onBg: "#ECFEFF", onSurface: "#DCF8FA", muted: "#80AEB8", accent: "#2DD4BF", accentDark: "#0F766E", border: "#3D5EEAD4", isLight: false },
    { id: "OCEAN_ABYSS", fr: "Abysse Océan", en: "Ocean Abyss", bg: "#07131E", surface: "#0F2233", elevated: "#17324A", onBg: "#EDF6FF", onSurface: "#E2F0FC", muted: "#86ACC9", accent: "#4CC9F0", accentDark: "#156985", border: "#3393DDF7", isLight: false },
    { id: "ROYAL_VELVET", fr: "Velours Royal", en: "Royal Velvet", bg: "#130D1B", surface: "#20162E", elevated: "#2E2042", onBg: "#F7F1FF", onSurface: "#EEE5FA", muted: "#A996C4", accent: "#C084FC", accentDark: "#6B32A8", border: "#33D8B4FE", isLight: false },
    { id: "BORDEAUX_LOUNGE", fr: "Bordeaux Salon", en: "Bordeaux Lounge", bg: "#17080D", surface: "#280E17", elevated: "#3B1623", onBg: "#FDF2F4", onSurface: "#F7E4E8", muted: "#C295A1", accent: "#F0B7A4", accentDark: "#8F4736", border: "#3DF5C2B4", isLight: false },
    { id: "SUNSET_MIAMI", fr: "Coucher Miami", en: "Miami Sunset", bg: "#1A0D1C", surface: "#2A162D", elevated: "#3D2042", onBg: "#FFF5F0", onSurface: "#FCE9E1", muted: "#C49AB5", accent: "#FF8C69", accentDark: "#AD3F24", border: "#42FFB38A", isLight: false },
    { id: "WARM_ESPRESSO", fr: "Espresso Chaud", en: "Warm Espresso", bg: "#17110D", surface: "#251B14", elevated: "#36281E", onBg: "#FAF3EB", onSurface: "#F3E7DA", muted: "#B59F8D", accent: "#F2B872", accentDark: "#8F5D24", border: "#33F2D2A9", isLight: false },
    { id: "TERRACOTTA_WARM", fr: "Terracotta", en: "Terracotta", bg: "#1C120E", surface: "#2D1D17", elevated: "#402920", onBg: "#FAF1E8", onSurface: "#F3E4D5", muted: "#C4A18C", accent: "#E07A5F", accentDark: "#8F3E28", border: "#3DF2CC8F", isLight: false },
    { id: "SAKURA_NIGHT", fr: "Sakura Kyoto", en: "Sakura Kyoto", bg: "#100E1B", surface: "#1C182D", elevated: "#2A2442", onBg: "#FCF3F7", onSurface: "#F5E6EE", muted: "#B39EB8", accent: "#F9A8D4", accentDark: "#9B4274", border: "#3AFBCFE8", isLight: false },
    { id: "SYNTHWAVE_NEON", fr: "Néon Synthwave", en: "Synthwave Neon", bg: "#0C071A", surface: "#190E33", elevated: "#27174D", onBg: "#FFF2FB", onSurface: "#F8E6F8", muted: "#B58ED1", accent: "#FF4FD8", accentDark: "#91187A", border: "#4438F9D7", isLight: false },
    { id: "CYBERPUNK_GOLD", fr: "Cyberpunk Or", en: "Cyberpunk Gold", bg: "#0A0B0F", surface: "#141720", elevated: "#1F2433", onBg: "#F8FAFC", onSurface: "#EFF4FA", muted: "#8FA2B8", accent: "#FACC15", accentDark: "#856B06", border: "#4A22D3EE", isLight: false },
    { id: "NORDIC_SLATE", fr: "Ardoise Nordique", en: "Nordic Slate", bg: "#161B22", surface: "#212832", elevated: "#2D3644", onBg: "#ECEFF4", onSurface: "#E5E9F0", muted: "#9AA7B8", accent: "#88C0D0", accentDark: "#3E6F7E", border: "#33D8DEE9", isLight: false },
    { id: "PEARL_DAYLIGHT", fr: "Perle Lumière", en: "Pearl Daylight", bg: "#F3EFE8", surface: "#FFFFFF", elevated: "#E9E2D8", onBg: "#1C1917", onSurface: "#26221F", muted: "#6B635C", accent: "#C26D3D", accentDark: "#8A441F", border: "#2A1C1917", isLight: true },
    { id: "COFFEE_CREAM", fr: "Café Crème", en: "Coffee Cream", bg: "#F6EFE6", surface: "#FFFBF6", elevated: "#EADCCF", onBg: "#261A12", onSurface: "#312218", muted: "#7A6353", accent: "#8C4E27", accentDark: "#5A2F14", border: "#2D3B2516", isLight: true },
    { id: "SAND_DUNES", fr: "Sable du Désert", en: "Desert Sand", bg: "#F5EFE4", surface: "#FCF9F2", elevated: "#E7DEC9", onBg: "#241E16", onSurface: "#2F281E", muted: "#756B5B", accent: "#B45309", accentDark: "#78350F", border: "#2E382E1E", isLight: true },
    { id: "SKY_AERO_LIGHT", fr: "Ciel Azur", en: "Sky Azure", bg: "#ECF5FC", surface: "#F8FCFF", elevated: "#D9EAF8", onBg: "#0F1E2E", onSurface: "#162A3E", muted: "#526E87", accent: "#0284C7", accentDark: "#0369A1", border: "#2C0F2E4A", isLight: true },
    { id: "LAVENDER_MIST", fr: "Brume Lavande", en: "Lavender Mist", bg: "#F3EFFA", surface: "#FAF8FF", elevated: "#E5DCF5", onBg: "#1D152E", onSurface: "#261C3B", muted: "#6B5D87", accent: "#6D28D9", accentDark: "#4C1D95", border: "#2C2D1B4E", isLight: true },
    { id: "SAGE_STUDIO", fr: "Atelier Sauge", en: "Sage Studio", bg: "#E8EEE9", surface: "#F7FAF7", elevated: "#D8E4DB", onBg: "#17221B", onSurface: "#1E2D24", muted: "#53695B", accent: "#2D7A56", accentDark: "#1B4F37", border: "#2817221B", isLight: true },
    { id: "PAPER_EINK_LIGHT", fr: "Papier E-Ink", en: "Paper E-Ink", bg: "#F2EFE9", surface: "#FAF8F4", elevated: "#E5E0D6", onBg: "#18181B", onSurface: "#222226", muted: "#5D5D66", accent: "#27272A", accentDark: "#52525B", border: "#3018181B", isLight: true },
    { id: "HIGH_CONTRAST", fr: "Contraste Max", en: "High Contrast", bg: "#000000", surface: "#141414", elevated: "#242424", onBg: "#FFFFFF", onSurface: "#FFFFFF", muted: "#D4D4D4", accent: "#FFE600", accentDark: "#998A00", border: "#CCFFFFFF", isLight: false }
];

var ACCENTS = [
    { fr: "Cuivre", en: "Copper", hex: "#E8A87C" },
    { fr: "Or", en: "Gold", hex: "#E5C16C" },
    { fr: "Corail", en: "Coral", hex: "#FF7A6B" },
    { fr: "Émeraude", en: "Emerald", hex: "#4ADE80" },
    { fr: "Cyan", en: "Cyan", hex: "#38BDF8" },
    { fr: "Indigo", en: "Indigo", hex: "#818CF8" },
    { fr: "Violet", en: "Violet", hex: "#C084FC" },
    { fr: "Rose Néon", en: "Neon Pink", hex: "#F472B6" },
    { fr: "Sauge", en: "Sage", hex: "#8FB8A2" },
    { fr: "Ivoire", en: "Ivory", hex: "#F5EFE6" },
    { fr: "Ambre", en: "Amber", hex: "#F59E0B" },
    { fr: "Rubis", en: "Ruby", hex: "#FB7185" },
    { fr: "Menthe", en: "Mint", hex: "#2DD4BF" },
    { fr: "Lavande", en: "Lavender", hex: "#A78BFA" },
    { fr: "Titane", en: "Titanium", hex: "#D6CFC2" },
    { fr: "Pêche", en: "Peach", hex: "#FFA07A" },
    { fr: "Bleu Azur", en: "Sky Blue", hex: "#0EA5E9" },
    { fr: "Terracotta", en: "Terracotta", hex: "#E07A5F" }
];

var SCENARIOS = [
    { id: "PURE_DOCK", fr: "Épuré (Défaut)", en: "Pure Dock (Default)", catFr: "Essentiels" },
    { id: "CINEMA_SCOPE", fr: "Cinéma 2.35", en: "Cinema Scope", catFr: "Cinéma" },
    { id: "GLASS_LOUNGE", fr: "Salon Verre", en: "Glass Lounge", catFr: "Moderne" },
    { id: "LEFT_RAIL", fr: "Barre Latérale", en: "Left Rail", catFr: "Productif" },
    { id: "WATCH_DIAL", fr: "Cadran Horloge", en: "Watch Dial", catFr: "Artistique" },
    { id: "WIDGET_SHELF", fr: "Étagères Noyer", en: "Widget Shelf", catFr: "Cosy" },
    { id: "ZEN_MINIMAL", fr: "Zen Minimal", en: "Zen Minimal", catFr: "Minimal" },
    { id: "MOSAIC_BENTO", fr: "Mosaïque Bento", en: "Mosaic Bento", catFr: "Moderne" },
    { id: "HORIZON_STRIP", fr: "Ruban Horizon", en: "Horizon Strip", catFr: "Cinéma" },
    { id: "EXHIBIT_GALLERY", fr: "Galerie d'Art", en: "Exhibit Gallery", catFr: "Artistique" },
    { id: "EDITORIAL_MAG", fr: "Éditorial Cuivre", en: "Editorial Copper", catFr: "Essentiels" },
    { id: "CONSTELLATION", fr: "Constellation", en: "Constellation", catFr: "Artistique" },
    { id: "STAGE_SPOTLIGHT", fr: "Scène Théâtre", en: "Stage Spotlight", catFr: "Cinéma" },
    { id: "PHOTO_DESK", fr: "Bureau Polaroid", en: "Photo Desk", catFr: "Cosy" },
    { id: "COMPACT_BOX", fr: "Mode Dense", en: "Compact Power", catFr: "Productif" },
    { id: "TIME_1960S", fr: "Machine 1960 · Radio", en: "1960s Teak Radio", catFr: "Machine à Temps" },
    { id: "TIME_1970S", fr: "Machine 1970 · Hi-Fi", en: "1970s Hi-Fi Rack", catFr: "Machine à Temps" },
    { id: "TIME_1980S", fr: "Machine 1980 · Néon", en: "1980s Synthwave", catFr: "Machine à Temps" },
    { id: "TIME_1990S", fr: "Machine 1990 · Bureau", en: "1990s Classic Desk", catFr: "Machine à Temps" },
    { id: "TIME_2000S", fr: "Machine 2000 · Aero", en: "2000s Glossy Aero", catFr: "Machine à Temps" },
    { id: "HIGH_LEGIBILITY", fr: "Haute Lisibilité", en: "High Legibility", catFr: "Essentiels" },
    { id: "PAINTED_RIVER", fr: "Aquarelle Rivière", en: "Painted River", catFr: "Artistique" },
    { id: "RAINY_WINDOW", fr: "Fenêtre Pluvieuse", en: "Rainy Window", catFr: "Cosy" },
    { id: "SPLIT_DASHBOARD", fr: "Tableau de Bord", en: "Dashboard", catFr: "Productif" }
];

var ARTWORKS = [
    { id: "COPPER_DUSK", fr: "Crépuscule Cuivre", en: "Copper Dusk", roomFr: "Studio" },
    { id: "SHEER_CURTAIN", fr: "Rideau Voile", en: "Sheer Curtain", roomFr: "Studio" },
    { id: "OBSIDIAN_SILK", fr: "Soie Obsidienne", en: "Obsidian Silk", roomFr: "Studio" },
    { id: "WARM_ATELIER", fr: "Atelier Lumière", en: "Warm Atelier", roomFr: "Studio" },
    { id: "ALPINE_MIST", fr: "Brume Alpine", en: "Alpine Mist", roomFr: "Nature" },
    { id: "COASTAL_HORIZON", fr: "Côte Atlantique", en: "Coastal Horizon", roomFr: "Nature" },
    { id: "MIDNIGHT_FJORD", fr: "Fjord de Minuit", en: "Midnight Fjord", roomFr: "Nature" },
    { id: "DESERT_DUNES", fr: "Dunes d'Or", en: "Golden Dunes", roomFr: "Nature" },
    { id: "INK_LANDSCAPE", fr: "Paysage d'Encre", en: "Ink Landscape", roomFr: "Papier & Encre" },
    { id: "FOLDED_HORIZON", fr: "Origami Horizon", en: "Folded Horizon", roomFr: "Papier & Encre" },
    { id: "BOTANICAL_SHADOW", fr: "Ombre Botanique", en: "Botanical Shadow", roomFr: "Papier & Encre" },
    { id: "IVORY_TERRACE", fr: "Terrasse Ivoire", en: "Ivory Terrace", roomFr: "Papier & Encre" },
    { id: "BRUTALIST_ARCH", fr: "Arche Brutaliste", en: "Brutalist Arch", roomFr: "Architecture" },
    { id: "KYOTO_WOOD", fr: "Pavillon Kyoto", en: "Kyoto Pavilion", roomFr: "Architecture" },
    { id: "GLASS_ATRIUM", fr: "Atrium Verre", en: "Glass Atrium", roomFr: "Architecture" },
    { id: "GALLERY_WALL", fr: "Mur de Musée", en: "Gallery Wall", roomFr: "Architecture" },
    { id: "NOIR_CINEMA", fr: "Cinéma Noir", en: "Noir Cinema", roomFr: "Cinéma" },
    { id: "PROJECTION_BEAM", fr: "Faisceau 35mm", en: "35mm Projection", roomFr: "Cinéma" },
    { id: "VELVET_THEATER", fr: "Théâtre Velours", en: "Velvet Theater", roomFr: "Cinéma" },
    { id: "RETRO_DRIVEIN", fr: "Drive-In 1984", en: "Drive-In 1984", roomFr: "Cinéma" },
    { id: "SOLAR_ECLIPSE", fr: "Éclipse Solaire", en: "Solar Eclipse", roomFr: "Abstrait" },
    { id: "LIQUID_AMBER", fr: "Ambre Liquide", en: "Liquid Amber", roomFr: "Abstrait" },
    { id: "NORTHERN_PRISM", fr: "Prisme Boréal", en: "Northern Prism", roomFr: "Abstrait" },
    { id: "STILL_LIFE_VASE", fr: "Nature Morte", en: "Still Life", roomFr: "Abstrait" }
];

var MOTION_WORLDS = [
    { id: "NONE", fr: "Statique (Éco)", en: "Static (Eco)" },
    { id: "AURORA", fr: "Aurore Boréale", en: "Aurora Borealis" },
    { id: "INK_BLOOM", fr: "Encre Sumi-e", en: "Ink Bloom" },
    { id: "FLOATING_LANTERNS", fr: "Lanternes Célestes", en: "Floating Lanterns" },
    { id: "BLUEPRINT", fr: "Plan Architecte", en: "Blueprint" },
    { id: "FIREPLACE", fr: "Cheminée Cosy", en: "Cozy Fireplace" },
    { id: "OCEAN_HORIZON", fr: "Horizon Océan", en: "Ocean Horizon" },
    { id: "STARLIGHT", fr: "Nébuleuse Étoilée", en: "Starlight Nebula" },
    { id: "RAIN_GLASS", fr: "Pluie sur Vitre", en: "Rain on Glass" },
    { id: "FIREFLY_MEADOW", fr: "Prairie Lucioles", en: "Firefly Meadow" },
    { id: "SILK_WAVES", fr: "Rubans de Soie", en: "Silk Waves" },
    { id: "SOLAR_CYCLE", fr: "Cycle Solaire", en: "Solar Cycle" },
    { id: "LIVING_WEATHER", fr: "Météo Vivante", en: "Living Weather" }
];

var CLOCK_STYLES = [
    { id: "EDITORIAL_SERIF", fr: "Éditorial Serif", en: "Editorial Serif" },
    { id: "CLEAN_SANS", fr: "Moderne Sans", en: "Clean Sans" },
    { id: "MINIMAL_DIGITAL", fr: "Digital Fin", en: "Minimal Digital" },
    { id: "ANALOG_DIAL", fr: "Cadran Analogique", en: "Analog Watch" },
    { id: "FLIP_CLOCK", fr: "Volets Rétro", en: "Flip Clock" },
    { id: "VERTICAL_ZEN", fr: "Zen Vertical", en: "Vertical Zen" },
    { id: "DUAL_WORLD", fr: "Double Fuseau", en: "Dual World" },
    { id: "COMPACT", fr: "Discret (Pilule)", en: "Compact Pill" }
];

var DOCK_SURFACES = [
    { id: "FLOWING_GLASS", fr: "Verre Fluide", en: "Flowing Glass" },
    { id: "TRANSLUCENT_GLASS", fr: "Verre Translucide", en: "Translucent Glass" },
    { id: "FROSTED_GLASS", fr: "Verre Dépoli", en: "Frosted Glass" },
    { id: "SOLID_DARK", fr: "Sombre Mat", en: "Solid Dark" },
    { id: "SOLID_LIGHT", fr: "Clair Satiné", en: "Solid Light" },
    { id: "WARM_WOOD", fr: "Bois Noyer", en: "Warm Wood" },
    { id: "TRANSPARENT", fr: "Sans fond", en: "No Background" }
];

var DOCK_SHAPES = [
    { id: "ROUNDED", fr: "Arrondi", en: "Rounded", radius: 22 },
    { id: "SLIGHTLY_ROUNDED", fr: "Doux", en: "Soft", radius: 12 },
    { id: "SHARP", fr: "Angles nets", en: "Sharp", radius: 3 },
    { id: "CAPSULE", fr: "Capsule", en: "Capsule", radius: 34 },
    { id: "FLOATING_ISLAND", fr: "Îlot", en: "Island", radius: 28 }
];

var ICON_COLLECTIONS = [
    { id: "ORIGINAL", fr: "Originaux", en: "Original" },
    { id: "FOUNDRY", fr: "Fonderie", en: "Foundry" },
    { id: "PAPER_WORKSHOP", fr: "Papier", en: "Paper" },
    { id: "GLASS_PRISM", fr: "Prisme Verre", en: "Glass Prism" },
    { id: "MONOCHROME_INK", fr: "Encre N&B", en: "Monochrome" },
    { id: "NEON_PULSE", fr: "Néon", en: "Neon Pulse" },
    { id: "MARBLE_STUDIO", fr: "Marbre", en: "Marble" },
    { id: "RETRO_CRT", fr: "Rétro CRT", en: "Retro CRT" },
    { id: "PASTEL_CLAY", fr: "Argile Pastel", en: "Pastel Clay" },
    { id: "WALLPAPER_ADAPTIVE", fr: "Harmonie", en: "Adaptive" }
];

var ICON_SHAPES = [
    { id: "ROUNDED_SQUARE", fr: "Carré arrondi", en: "Rounded" },
    { id: "CONTINUOUS", fr: "Squircle", en: "Squircle" },
    { id: "CIRCLE", fr: "Cercle", en: "Circle" },
    { id: "SQUARE", fr: "Carré net", en: "Square" },
    { id: "SOFT_PEBBLE", fr: "Galet", en: "Pebble" },
    { id: "BEVELLED", fr: "Biseauté", en: "Bevelled" }
];

function resolvePalette(themeId, customAccentHex) {
    var base = THEMES[0];
    for (var i = 0; i < THEMES.length; i++) {
        if (THEMES[i].id === themeId) {
            base = THEMES[i];
            break;
        }
    }
    var copie = {
        id: base.id,
        bg: base.bg,
        surface: base.surface,
        elevated: base.elevated,
        onBg: base.onBg,
        onSurface: base.onSurface,
        muted: base.muted,
        accent: base.accent,
        accentDark: base.accentDark,
        border: base.border,
        isLight: base.isLight
    };
    if (customAccentHex && /^#[0-9A-Fa-f]{6}$/.test(customAccentHex)) {
        copie.accent = customAccentHex;
    }
    return copie;
}

function artworkTitle(artworkId, estFr) {
    for (var i = 0; i < ARTWORKS.length; i++) {
        if (ARTWORKS[i].id === artworkId) {
            return estFr ? ARTWORKS[i].fr : ARTWORKS[i].en;
        }
    }
    return estFr ? "Crépuscule Cuivre" : "Copper Dusk";
}

function dockRadius(shapeId) {
    for (var i = 0; i < DOCK_SHAPES.length; i++) {
        if (DOCK_SHAPES[i].id === shapeId) {
            return DOCK_SHAPES[i].radius;
        }
    }
    return 22;
}

function isTimeMachine(scenarioId) {
    return scenarioId === "TIME_1960S" || scenarioId === "TIME_1970S" ||
        scenarioId === "TIME_1980S" || scenarioId === "TIME_1990S" || scenarioId === "TIME_2000S";
}

function tr(estFr, fr, en) {
    return estFr ? fr : en;
}

function qmlAlpha(hex, alpha) {
    var a = Math.max(0, Math.min(255, Math.round(alpha * 255)));
    var ah = (a < 16 ? "0" : "") + a.toString(16);
    var corps = (hex && hex.charAt(0) === "#" && hex.length === 7)
        ? hex.slice(1)
        : ((hex && hex.charAt(0) === "#" && hex.length === 9) ? hex.slice(3) : "171A22");
    return "#" + ah + corps;
}

function cssColor(hex, alphaOverride) {
    if (!hex || hex.charAt(0) !== "#") {
        return "rgba(232,168,124,0.35)";
    }
    var a = 1.0;
    var corps = hex.slice(1);
    if (corps.length === 8) {
        a = parseInt(corps.slice(0, 2), 16) / 255.0;
        corps = corps.slice(2);
    }
    if (alphaOverride !== undefined) {
        a = alphaOverride;
    }
    var r = parseInt(corps.slice(0, 2), 16);
    var g = parseInt(corps.slice(2, 4), 16);
    var b = parseInt(corps.slice(4, 6), 16);
    return "rgba(" + r + "," + g + "," + b + "," + a.toFixed(3) + ")";
}
