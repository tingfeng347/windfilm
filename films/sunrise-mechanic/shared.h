// Shared material IDs and uniform buffer layout.
enum SetID { TOWN, DECK, MACHINE, VAULT, ARK };
enum Surface {
    STEEL, INK, IRON, NICKEL, BRASS, COPPER, IVORY, OLDRED, WARNING, RUBBER, PAINT,
    WARM, COOL, RED, LAMP, STRIPE, SLOTS, PANEL, MESH, LOGO, RUST, WOOD, WHITE,
    // Town
    STONE, WALL, MINT, WINDOWS, GLASS, SUNGLASS, ROOF, TILE, RIVER, ASPHALT, TRACK, 
    TREE, BARK, LEAF, BIRD, MOUNTAIN, SNOW, FAR, GRASS, HEADLAMP,
    // Custodian
    SUIT, LEMON, REFLECT, BOOT, SEAM, WOOL, DENIM, GLOVE, KNIT, LEATHER,
    SKIN, LIP, REDSKIN, FURROW, HAIR, HAIRDARK, EYE, PUPIL, SCLERA, SPECS, BUTTON, EAR,
    // Cabinet and station
    ENAMEL, CHIP, BRICK, DIAL, LABEL, STAMP, WIRE, GOLD, BULB, FLUX, THROAT, CURRENT,
    DEADCELL, PLASMA, JADE, OFF, GUIDE, RUBY, PORT, SPARK, DUST, STEAM, OIL,
    // Light plant and ark
    ROSETTE, CORONA, SOLAR, CEILING, SKYLIGHT, RIMLIGHT, HULL, HULLGRAY, HULLRED,
    CERAMIC, THRUSTER, PLUME, PANE, HABITAT, ARRAY, BEACON, CABLE, VENT, RAD,
};
struct Shot {
    Q eye, right, up, ahead;      // tangent of field angle, aspect, near and focal distance 
    Q light, lx, ly, origin;      // key and orthographic shadow basis
    Q info, time, sun, stage;     // dimensions, shutter, daylight and set
    Q emitter, working, data;    // practical lights and animation data
    Q spectacles[3];             // optical centre and two axes of the head
};
