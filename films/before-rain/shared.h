enum SetID { STREET, CLOSE, ORBIT, CLIMB, RING };
struct Shot {
    Q eye, right, up, ahead;  // w: tan half horizontal FOV, height/width, zNear, focus distance
    Q light, lx, ly, origin;
    Q info, time, sun, stage; // width,height,jitterX,Y (NDC); time (seconds,0,sampleIdx,count); stage.x = SetID
    Q field, umbrella, data;
};
enum FilmMaterial {
    SHAFT=1, STAY, CABLE, CARBON, LACQUER, ENAMEL, BEACON, GUIDE, AMBER, DRIP, FILM, ROAD
};
