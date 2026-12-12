enum Take { HORIZON, LISTEN, BENEATH, ASCENT, ANSWER };
enum Material {
    SHELL=1, SHELL_EDGE, CREAM, SUIT, PIPING, WEAVE, REFLECTOR, KNEEPAD,
    RUBBER, SEAL, PLASTIC, METAL, ALLOY, BRASS, BRONZE, VISOR, WINDOW,
    CABLE, LIGHT, SIGNAL, CARMINE, WEBBING, THREAD, PANEL, FOIL, TREAD, CERAMIC,
    ICE_EDGE=50, SERAC, FLOE, FROST, ICE_WALL, 
    MANTLE=100, FIN, FILAMENT, CHORD, FIBER, CAPILLARY, EMBER, IRIS, INNER, KITE, GILL,
    PALM=150, DIGIT, VESSEL, TENDON, PAD, WEB, PORE, WRIST, PAPILLA
};
// Points and distances are in metres. The datum is the top of the ice.
struct Shot {
    Q eye, right, up, ahead; // tan(horizontalFOV/2), aspect^-1, near, plane in focus
    Q light, lx, ly, shadow; // sun, light-space axes, centre of local shadow
    Q info, time, take, knock;
    Q person, contact, lure, pulse, wake;
};
