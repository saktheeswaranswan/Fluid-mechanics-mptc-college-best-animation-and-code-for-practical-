/*=============================================================================
  3D FLUID MECHANICS LAB — APDE / PROCESSING ANDROID (P3D)
  COMPLETE REBUILD: PHYSICS, 3D PARTICLE ANIMATION, RENDERING & RESPONSIVE UI

  PIPE-FLOW VIEW
    1. Mass-conserving hydrodynamic entrance region with wall no-slip (u = 0),
       growing boundary layer delta(x), and accelerating irrotational core.
    2. Fully developed laminar Hagen-Poiseuille parabolic profile vs.
       turbulent 1/7th-power profile (60/49 = 1.22449 centerline factor).
    3. 3D axisymmetric extruded velocity-profile dome + color-mapped contour
       disk + 3D velocity vectors + developing boundary-layer core envelope.
    4. Coherent 3D swirling eddy vortices in unsteady turbulent flow and
       pulsatile laminar modulation in unsteady laminar flow.
    5. Delta-time normalized particle advection coupled directly to Umean.
    6. Distance-sampled pathlines, speed-scaled traces with 3D arrowheads,
       streamlines, and dispersing dye streakline filament.

  FLAT-PLATE VIEW
    7. External boundary layer over top plate surface (y = 0 wall datum) with
       unified 3D coordinates shared by particles, traces, and pathlines.
    8. Blasius laminar vs. turbulent 1/7th growth, plus laminar-transition-
       turbulent profile development in Developing + Turbulent mode.
    9. 3D boundary-layer surface, velocity-profile stations, displacement-
       deflected streamlines, dye streakline, and flat-plate telemetry.

  TARGET: APDE Android / Processing Java Mode (P3D Renderer, Landscape).
=============================================================================*/

// ------------------------------ CONSTANTS -----------------------------------

final int FLOW_LAMINAR   = 0;
final int FLOW_TURBULENT = 1;

final int GEOMETRY_PIPE  = 0;
final int GEOMETRY_PLATE = 1;

final int PIPE_PARTICLE_COUNT  = 140;
final int PLATE_PARTICLE_COUNT = 95;
final int MAX_PATH_POINTS      = 36;
final int MAX_STREAK_POINTS    = 190;

final float PIPE_LENGTH     = 440.0;
final float PIPE_RADIUS     = 75.0;
final float PIPE_DIAMETER_M = 0.080;
final float PIPE_ROUGH_M    = 0.00002;

final float PLATE_LENGTH    = 440.0;
final float PLATE_HALF_SPAN = 58.0;
final float PLATE_LENGTH_M  = 0.60;

final float VIS_SPEED_SCALE = 88.0;

final float WATER_RHO = 998.2;
final float WATER_MU  = 0.001002;
final float WATER_NU  = WATER_MU / WATER_RHO;

// ------------------------------ STATE & PARTICLES ---------------------------

Particle[] pipeParticles  = new Particle[PIPE_PARTICLE_COUNT];
Particle[] plateParticles = new Particle[PLATE_PARTICLE_COUNT];

ArrayList<StreakNode> pipeStreak  = new ArrayList<StreakNode>();
ArrayList<StreakNode> plateStreak = new ArrayList<StreakNode>();

int flowType     = FLOW_LAMINAR;
int geometryMode = GEOMETRY_PIPE;

boolean steadyFlow         = true;
boolean developingFlow     = true;
boolean simulationRunning  = true;

boolean showParticles      = true;
boolean showTraces         = true;
boolean showVectors        = true;
boolean showStreamlines    = true;
boolean showPathlines      = true;
boolean showStreakline     = true;
boolean showProfileSurface = true;

float meanVelocity   = 1.20;
float simulationTime = 0.0;
float dyeEmitTimer   = 0.0;
int   lastMillis     = 0;

float rotationY = -0.34;
float rotationX = -0.22;

float previousTouchX = 0;
float previousTouchY = 0;
boolean rotating     = false;

// ------------------------------ UI & LAYOUT METRICS -------------------------

float uiScale      = 1.0;
float sceneScale   = 1.0;
float sceneCenterX = 0;
float sceneCenterY = 0;

int uiMargin   = 10;
int uiGap      = 6;
int btnHeight  = 34;
int btnWidth   = 100;
int dockTopY   = 500;
int headerH    = 58;
int hudWidth   = 310;
int hudHeight  = 122;

final int DOCK_ROWS = 4;
final int DOCK_COLS = 5;

PShape particleSphere;

int backgroundColor = 0xFF07131F;
int interfaceWhite  = 0xFFF2F6FA;

String[] flowNames = { "LAMINAR", "TURBULENT" };

// ------------------------------ LIFECYCLE -----------------------------------

void settings() {
  fullScreen(P3D);
  smooth(4);
}

void setup() {
  orientation(LANDSCAPE);
  textFont(createFont("SansSerif", 20, true));

  noStroke();
  fill(255);
  sphereDetail(8);
  particleSphere = createShape(SPHERE, 3.2);
  particleSphere.setStroke(false);
  particleSphere.disableStyle();

  computeLayoutMetrics();
  initializeSimulation();
  lastMillis = millis();
}

void computeLayoutMetrics() {
  uiScale = constrain(min(width / 1280.0, height / 720.0), 0.62, 2.2);

  uiMargin  = max(6, round(10 * uiScale));
  uiGap     = max(4, round(6 * uiScale));
  btnHeight = max(22, round(34 * uiScale));

  int dockHeight = DOCK_ROWS * btnHeight + (DOCK_ROWS - 1) * uiGap + uiMargin;
  dockTopY = height - dockHeight;
  btnWidth = (width - 2 * uiMargin - (DOCK_COLS - 1) * uiGap) / DOCK_COLS;

  headerH   = round(58 * uiScale);
  hudWidth  = min(round(340 * uiScale), round(width * 0.40));
  hudHeight = round(122 * uiScale);

  float vpTop = headerH;
  float vpBot = dockTopY - uiMargin;
  float vpH   = max(120.0, vpBot - vpTop);

  sceneCenterX = width * 0.50;
  sceneCenterY = vpTop + vpH * 0.50;

  sceneScale = min((width * 0.62) / 440.0, (vpH * 0.72) / 172.0);
  sceneScale = max(0.55, sceneScale);
}

void initializeSimulation() {
  for (int i = 0; i < PIPE_PARTICLE_COUNT; i++) {
    pipeParticles[i] = new Particle(
      random(-PIPE_LENGTH * 0.49, PIPE_LENGTH * 0.49),
      randomDiskRadius(),
      random(TWO_PI),
      0.0,
      random(TWO_PI)
    );
  }

  for (int i = 0; i < PLATE_PARTICLE_COUNT; i++) {
    plateParticles[i] = new Particle(
      random(-PLATE_LENGTH * 0.49, PLATE_LENGTH * 0.49),
      random(2.2, PLATE_HALF_SPAN * 0.96),
      0.0,
      random(-PLATE_HALF_SPAN * 0.88, PLATE_HALF_SPAN * 0.88),
      random(TWO_PI)
    );
  }

  pipeStreak.clear();
  plateStreak.clear();
  simulationTime = 0.0;
  dyeEmitTimer   = 0.0;
}

float randomDiskRadius() {
  return sqrt(random(1.0)) * PIPE_RADIUS * 0.94;
}

// ------------------------------ MAIN DRAW LOOP ------------------------------

void draw() {
  computeLayoutMetrics();
  background(backgroundColor);

  int now = millis();
  float dt = (now - lastMillis) / 1000.0;
  lastMillis = now;
  dt = constrain(dt, 0.001, 0.045);

  if (simulationRunning) {
    simulationTime += dt;
    updateSimulation(dt);
  }

  pushMatrix();
  translate(sceneCenterX, sceneCenterY, 0);
  scale(sceneScale);
  rotateX(rotationX);
  rotateY(rotationY);

  if (geometryMode == GEOMETRY_PIPE) {
    drawPipeScene();
  } else {
    drawPlateScene();
  }

  noLights();
  popMatrix();

  drawHeaderAndLegend();
  drawTelemetryHUD();
  drawControlPanel();
}

void enableSceneLights() {
  ambientLight(115, 130, 150);
  directionalLight(225, 238, 255, 0.35, 0.60, -0.75);
}

// ------------------------------ SIMULATION UPDATE ---------------------------

void updateSimulation(float dt) {
  if (geometryMode == GEOMETRY_PIPE) {
    updatePipeParticles(dt);
  } else {
    updatePlateParticles(dt);
  }
}

float effectiveMeanVelocity() {
  if (flowType == FLOW_LAMINAR && !steadyFlow) {
    return meanVelocity * (1.0 + 0.28 * sin(simulationTime * 3.0));
  }
  return meanVelocity;
}

// ------------------------------ PIPE VELOCITY MODEL -------------------------

float pipeBoundaryLayerRatio(float xRatio) {
  if (!developingFlow) {
    return 1.0;
  }
  float xMerge = (flowType == FLOW_LAMINAR) ? 0.72 : 0.36;
  float expP   = (flowType == FLOW_LAMINAR) ? 0.50 : 0.65;
  return constrain(pow(max(xRatio, 0.002) / xMerge, expP), 0.06, 1.0);
}

float pipeVelocity(float radiusRatio, float x) {
  radiusRatio = constrain(radiusRatio, 0.0, 1.0);

  float uBase  = effectiveMeanVelocity();
  float xRatio = constrain((x + PIPE_LENGTH * 0.5) / PIPE_LENGTH, 0.0, 1.0);
  float d      = pipeBoundaryLayerRatio(xRatio);
  float eta    = constrain((1.0 - radiusRatio) / d, 0.0, 1.0);

  float profile;
  if (flowType == FLOW_LAMINAR) {
    float uCore = uBase / (1.0 - (2.0 / 3.0) * d + (1.0 / 6.0) * d * d);
    profile = uCore * (2.0 * eta - eta * eta);
  } else {
    float uCore = uBase / (1.0 - 0.25 * d + (1.0 / 15.0) * d * d);
    profile = uCore * ((eta <= 0.0) ? 0.0 : pow(eta, 1.0 / 7.0));
  }

  if (flowType == FLOW_TURBULENT && !steadyFlow) {
    float wallScale = 0.35 + 0.65 * sin(PI * constrain(radiusRatio, 0.02, 0.98));
    float noise = 0.055 * sin(simulationTime * 5.2 + x * 0.028 + radiusRatio * 11.0)
                + 0.032 * cos(simulationTime * 8.4 - x * 0.021 + radiusRatio * 17.0);
    profile *= 1.0 + noise * wallScale;
  }

  return max(0.0, profile);
}

// ------------------------------ PLATE VELOCITY MODEL ------------------------

float smoothStep(float edge0, float edge1, float val) {
  float t = constrain((val - edge0) / max(0.0001, edge1 - edge0), 0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

float plateTurbulentBlend(float xRatio) {
  if (flowType == FLOW_LAMINAR) {
    return 0.0;
  }
  if (!developingFlow) {
    return 1.0;
  }
  float xCritRatio = (500000.0 * WATER_NU / max(meanVelocity, 0.05)) / PLATE_LENGTH_M;
  float xTrans = constrain(min(xCritRatio, 0.34), 0.14, 0.45);
  return smoothStep(xTrans - 0.05, xTrans + 0.07, xRatio);
}

float plateBoundaryThicknessVis(float x, float blend) {
  float xRatio = constrain((x + PLATE_LENGTH * 0.5) / PLATE_LENGTH, 0.002, 1.0);
  float xMeters = xRatio * PLATE_LENGTH_M;
  float uInf = max(meanVelocity, 0.05);

  float dLam  = min(5.0 * sqrt(WATER_NU * xMeters / uInf) * 3800.0, PLATE_HALF_SPAN * 0.86);
  float dTurb = min(0.37 * pow(xMeters, 0.8) * pow(WATER_NU / uInf, 0.2) * 2600.0, PLATE_HALF_SPAN * 0.88);
  return max(2.5, lerp(dLam, dTurb, blend));
}

float plateVelocity(float yAbove, float x) {
  float dist   = max(0.0, yAbove);
  float xRatio = constrain((x + PLATE_LENGTH * 0.5) / PLATE_LENGTH, 0.002, 1.0);
  float blend  = plateTurbulentBlend(xRatio);
  float delta  = plateBoundaryThicknessVis(x, blend);
  float eta    = constrain(dist / delta, 0.0, 1.0);

  float uLam  = 2.0 * eta - eta * eta;
  float uTurb = (eta <= 0.0) ? 0.0 : pow(eta, 1.0 / 7.0);
  float u     = effectiveMeanVelocity() * lerp(uLam, uTurb, blend);

  if (flowType == FLOW_TURBULENT && !steadyFlow) {
    float blWeight = (dist < delta * 1.15) ? 1.0 : 0.25;
    float ripple = 0.048 * sin(simulationTime * 5.6 + x * 0.032 + dist * 0.09)
                 + 0.025 * cos(simulationTime * 9.1 - x * 0.024 + dist * 0.14);
    u *= 1.0 + ripple * blWeight;
  }

  return max(0.0, u);
}

// ------------------------------ PIPE ADVECTION & DYE ------------------------

void updatePipeParticles(float dt) {
  for (int i = 0; i < PIPE_PARTICLE_COUNT; i++) {
    Particle p = pipeParticles[i];
    p.addTrailIfMoved(true, 4.2);

    float ratio = p.rad / PIPE_RADIUS;
    float u = pipeVelocity(ratio, p.x);
    p.velocity = u;

    p.x += u * VIS_SPEED_SCALE * dt;

    if (flowType == FLOW_TURBULENT && !steadyFlow) {
      float wallDamp = sin(PI * constrain(ratio, 0.02, 0.98));
      float vr = 36.0 * wallDamp * sin(simulationTime * 4.2 + p.x * 0.032 + p.angle * 2.0 + p.seed);
      float vTheta = 1.65 * (0.45 + 0.55 * wallDamp) * cos(simulationTime * 3.5 - p.x * 0.028 + p.rad * 0.06 + p.seed);
      p.rad   = constrain(p.rad + vr * dt, 1.5, PIPE_RADIUS * 0.94);
      p.angle += vTheta * dt;
    }

    if (p.x > PIPE_LENGTH * 0.52) {
      p.x     = -PIPE_LENGTH * 0.52;
      p.rad   = randomDiskRadius();
      p.angle = random(TWO_PI);
      p.clearTrail();
    }
  }

  dyeEmitTimer += dt;
  while (dyeEmitTimer >= 0.032) {
    dyeEmitTimer -= 0.032;
    float initRad = (flowType == FLOW_LAMINAR) ? random(0.4, 2.2) : random(1.5, 4.5);
    pipeStreak.add(new StreakNode(
      -PIPE_LENGTH * 0.48,
      initRad,
      random(TWO_PI),
      0.0,
      random(TWO_PI)
    ));
  }

  for (int i = pipeStreak.size() - 1; i >= 0; i--) {
    StreakNode s = pipeStreak.get(i);
    float u = pipeVelocity(s.rad / PIPE_RADIUS, s.x);
    s.x += u * VIS_SPEED_SCALE * dt;

    if (flowType == FLOW_TURBULENT && !steadyFlow) {
      float spread = 42.0 * sin(simulationTime * 4.8 + s.x * 0.035 + s.seed);
      float swirl  = 2.1 * cos(simulationTime * 4.0 - s.x * 0.030 + s.seed);
      s.rad   = constrain(s.rad + spread * dt, 0.5, PIPE_RADIUS * 0.92);
      s.angle += swirl * dt;
    }

    if (s.x > PIPE_LENGTH * 0.52) {
      pipeStreak.remove(i);
    }
  }

  while (pipeStreak.size() > MAX_STREAK_POINTS) {
    pipeStreak.remove(0);
  }
}

// ------------------------------ PLATE ADVECTION & DYE -----------------------

void updatePlateParticles(float dt) {
  for (int i = 0; i < PLATE_PARTICLE_COUNT; i++) {
    Particle p = plateParticles[i];
    p.addTrailIfMoved(false, 4.2);

    float u = plateVelocity(p.rad, p.x);
    p.velocity = u;

    float dx = u * VIS_SPEED_SCALE * dt;
    p.x += dx;

    float xRatio = constrain((p.x + PLATE_LENGTH * 0.5) / PLATE_LENGTH, 0.002, 1.0);
    float blend  = plateTurbulentBlend(xRatio);
    float delta  = plateBoundaryThicknessVis(p.x, blend);
    if (p.rad < delta * 1.15) {
      float lift = (0.045 * delta / max(p.x + PLATE_LENGTH * 0.55, 25.0)) * dx;
      p.rad += lift;
    }

    if (flowType == FLOW_TURBULENT && !steadyFlow) {
      float blActivity = constrain(1.25 - p.rad / (delta + 12.0), 0.15, 1.0);
      float vy = 26.0 * blActivity * sin(simulationTime * 5.0 + p.x * 0.038 + p.zSpan * 0.05 + p.seed);
      float vz = 18.0 * blActivity * cos(simulationTime * 4.3 - p.x * 0.030 + p.rad * 0.07 + p.seed);
      p.rad   = constrain(p.rad + vy * dt, 1.8, PLATE_HALF_SPAN);
      p.zSpan = constrain(p.zSpan + vz * dt, -PLATE_HALF_SPAN * 0.90, PLATE_HALF_SPAN * 0.90);
    } else {
      p.rad = constrain(p.rad, 1.8, PLATE_HALF_SPAN);
    }

    if (p.x > PLATE_LENGTH * 0.52) {
      p.x     = -PLATE_LENGTH * 0.52;
      p.rad   = random(2.2, PLATE_HALF_SPAN * 0.96);
      p.zSpan = random(-PLATE_HALF_SPAN * 0.88, PLATE_HALF_SPAN * 0.88);
      p.clearTrail();
    }
  }

  dyeEmitTimer += dt;
  while (dyeEmitTimer >= 0.032) {
    dyeEmitTimer -= 0.032;
    plateStreak.add(new StreakNode(
      -PLATE_LENGTH * 0.48,
      7.5 + random(-1.2, 1.2),
      0.0,
      random(-1.5, 1.5),
      random(TWO_PI)
    ));
  }

  for (int i = plateStreak.size() - 1; i >= 0; i--) {
    StreakNode s = plateStreak.get(i);
    float u = plateVelocity(s.rad, s.x);
    float dx = u * VIS_SPEED_SCALE * dt;
    s.x += dx;

    float xRatio = constrain((s.x + PLATE_LENGTH * 0.5) / PLATE_LENGTH, 0.002, 1.0);
    float blend  = plateTurbulentBlend(xRatio);
    float delta  = plateBoundaryThicknessVis(s.x, blend);
    s.rad += (0.045 * delta / max(s.x + PLATE_LENGTH * 0.55, 25.0)) * dx;

    if (flowType == FLOW_TURBULENT && !steadyFlow) {
      float vy = 32.0 * sin(simulationTime * 5.2 + s.x * 0.04 + s.seed);
      float vz = 22.0 * cos(simulationTime * 4.4 - s.x * 0.03 + s.seed);
      s.rad   = constrain(s.rad + vy * dt, 1.5, PLATE_HALF_SPAN * 0.95);
      s.zSpan = constrain(s.zSpan + vz * dt, -PLATE_HALF_SPAN * 0.85, PLATE_HALF_SPAN * 0.85);
    }

    if (s.x > PLATE_LENGTH * 0.52) {
      plateStreak.remove(i);
    }
  }

  while (plateStreak.size() > MAX_STREAK_POINTS) {
    plateStreak.remove(0);
  }
}

// ------------------------------ SPEED COLOR HELPER --------------------------

int speedColor(float u, float uRefMax, int alphaVal) {
  float t = constrain(u / max(0.05, uRefMax), 0.0, 1.0);
  int cLow, cMid, cHigh;
  if (flowType == FLOW_LAMINAR) {
    cLow  = color(30, 115, 245, alphaVal);
    cMid  = color(40, 225, 255, alphaVal);
    cHigh = color(255, 210, 75, alphaVal);
  } else {
    cLow  = color(25, 175, 120, alphaVal);
    cMid  = color(85, 245, 130, alphaVal);
    cHigh = color(255, 175, 55, alphaVal);
  }
  if (t < 0.55) {
    return lerpColor(cLow, cMid, t / 0.55);
  }
  return lerpColor(cMid, cHigh, (t - 0.55) / 0.45);
}

void drawArrow3D(float x, float y, float z, float size) {
  line(x, y, z, x - size, y - size * 0.48, z);
  line(x, y, z, x - size, y + size * 0.48, z);
  line(x, y, z, x - size, y, z - size * 0.48);
  line(x, y, z, x - size, y, z + size * 0.48);
}

// ------------------------------ PIPE SCENE ----------------------------------

void drawPipeScene() {
  noLights();
  drawPipeAxisAndMarkers();

  if (showStreamlines) {
    drawPipeStreamlines();
  }
  if (showStreakline) {
    drawPipeStreakline();
  }
  if (showProfileSurface) {
    drawPipeProfileSurface();
  }
  if (showVectors) {
    drawPipeVelocityVectors();
  }
  if (showParticles) {
    drawPipeMolecules();
  }

  noLights();
  drawPipeFrameRings();

  hint(DISABLE_DEPTH_MASK);
  drawPipeGlassShell();
  hint(ENABLE_DEPTH_MASK);
}

void drawPipeAxisAndMarkers() {
  stroke(185, 210, 230, 95);
  strokeWeight(1.2);
  line(-PIPE_LENGTH * 0.54, 0, 0, PIPE_LENGTH * 0.54, 0, 0);
}

void drawPipeFrameRings() {
  stroke(115, 200, 245, 220);
  strokeWeight(2.0);
  noFill();
  drawPipeRing(-PIPE_LENGTH * 0.5);
  drawPipeRing(PIPE_LENGTH * 0.5);

  stroke(110, 190, 235, 70);
  strokeWeight(1.0);
  for (int i = 0; i < 12; i++) {
    float a = TWO_PI * i / 12.0;
    line(
      -PIPE_LENGTH * 0.5, PIPE_RADIUS * cos(a), PIPE_RADIUS * sin(a),
      PIPE_LENGTH * 0.5,  PIPE_RADIUS * cos(a), PIPE_RADIUS * sin(a)
    );
  }
}

void drawPipeGlassShell() {
  noStroke();
  fill(45, 115, 165, 38);

  int segs = 40;
  for (int i = 0; i < segs; i++) {
    float a1 = TWO_PI * i / segs;
    float a2 = TWO_PI * (i + 1) / segs;
    beginShape(QUAD_STRIP);
    for (int j = 0; j <= 18; j++) {
      float x = map(j, 0, 18, -PIPE_LENGTH * 0.5, PIPE_LENGTH * 0.5);
      vertex(x, PIPE_RADIUS * cos(a1), PIPE_RADIUS * sin(a1));
      vertex(x, PIPE_RADIUS * cos(a2), PIPE_RADIUS * sin(a2));
    }
    endShape();
  }
}

void drawPipeRing(float x) {
  beginShape();
  for (int i = 0; i <= 72; i++) {
    float a = TWO_PI * i / 72.0;
    vertex(x, PIPE_RADIUS * cos(a), PIPE_RADIUS * sin(a));
  }
  endShape();
}

void drawPipeProfileSurface() {
  float xDome    = PIPE_LENGTH * 0.14;
  float uRefMax  = max(0.05, 2.0 * meanVelocity);
  float domeMaxX = 82.0;

  int radialSteps  = 18;
  int angularSteps = 32;

  // 1. 3D axisymmetric extruded velocity-profile dome.
  for (int j = 0; j < radialSteps; j++) {
    float r1 = j / (float)radialSteps;
    float r2 = (j + 1) / (float)radialSteps;

    float u1 = pipeVelocity(r1, xDome);
    float u2 = pipeVelocity(r2, xDome);

    float dx1 = map(u1, 0, uRefMax, 0, domeMaxX);
    float dx2 = map(u2, 0, uRefMax, 0, domeMaxX);

    int c1 = speedColor(u1, uRefMax, 145);
    int c2 = speedColor(u2, uRefMax, 145);

    noStroke();
    beginShape(QUAD_STRIP);
    for (int k = 0; k <= angularSteps; k++) {
      float a  = TWO_PI * k / angularSteps;
      float ca = cos(a);
      float sa = sin(a);

      fill(c1);
      vertex(xDome + dx1, PIPE_RADIUS * r1 * ca, PIPE_RADIUS * r1 * sa);

      fill(c2);
      vertex(xDome + dx2, PIPE_RADIUS * r2 * ca, PIPE_RADIUS * r2 * sa);
    }
    endShape();
  }

  // 2. Cross-sectional velocity contour disk at dome base xDome.
  for (int j = 0; j < radialSteps; j++) {
    float r1 = j / (float)radialSteps;
    float r2 = (j + 1) / (float)radialSteps;
    float uMid = pipeVelocity((r1 + r2) * 0.5, xDome);
    fill(speedColor(uMid, uRefMax, 72));
    noStroke();
    beginShape(QUAD_STRIP);
    for (int k = 0; k <= angularSteps; k++) {
      float a = TWO_PI * k / angularSteps;
      vertex(xDome, PIPE_RADIUS * r1 * cos(a), PIPE_RADIUS * r1 * sin(a));
      vertex(xDome, PIPE_RADIUS * r2 * cos(a), PIPE_RADIUS * r2 * sin(a));
    }
    endShape();
  }

  // 3. Developing boundary-layer envelope showing shrinking irrotational core.
  if (developingFlow) {
    noFill();
    stroke(255, 210, 95, 190);
    strokeWeight(2.0);
    for (int sign = -1; sign <= 1; sign += 2) {
      beginShape();
      for (int i = 0; i <= 40; i++) {
        float xRatio = i / 40.0;
        float x = map(xRatio, 0, 1, -PIPE_LENGTH * 0.5, PIPE_LENGTH * 0.5);
        float d = pipeBoundaryLayerRatio(xRatio);
        float coreR = PIPE_RADIUS * (1.0 - d);
        vertex(x, sign * coreR, 0);
      }
      endShape();
    }
  }
}

void drawPipeVelocityVectors() {
  float uRefMax = max(0.05, 2.0 * meanVelocity);
  int xCount = 6;
  int rCount = 6;

  // Longitudinal cutaway vectors showing profile development.
  for (int i = 0; i < xCount; i++) {
    float x = map(i, 0, xCount - 1, -PIPE_LENGTH * 0.44, PIPE_LENGTH * 0.02);
    for (int j = -rCount; j <= rCount; j++) {
      float rRatio = abs(j) / (float)(rCount + 0.5);
      float y = PIPE_RADIUS * (j / (float)(rCount + 0.5));
      float u = pipeVelocity(rRatio, x);
      float len = map(u, 0, uRefMax, 2, 34);

      stroke(speedColor(u, uRefMax, 220));
      strokeWeight(1.8);
      line(x, y, 0, x + len, y, 0);
      if (len > 5) {
        drawArrow3D(x + len, y, 0, 5.5);
      }
    }
  }

  // 3D velocity vectors inside the axisymmetric dome at xDome.
  float xDome = PIPE_LENGTH * 0.14;
  for (int ring = 0; ring <= 4; ring++) {
    float rRatio = ring / 4.5;
    int spokes = (ring == 0) ? 1 : 8;
    for (int k = 0; k < spokes; k++) {
      float a = TWO_PI * k / spokes;
      float y = PIPE_RADIUS * rRatio * cos(a);
      float z = PIPE_RADIUS * rRatio * sin(a);
      float u = pipeVelocity(rRatio, xDome);
      float len = map(u, 0, uRefMax, 2, 76);

      stroke(speedColor(u, uRefMax, 240));
      strokeWeight(2.0);
      line(xDome, y, z, xDome + len, y, z);
      if (len > 6) {
        drawArrow3D(xDome + len, y, z, 6.5);
      }
    }
  }
}

void drawPipeStreamlines() {
  int count = 12;
  for (int i = 0; i < count; i++) {
    float r = PIPE_RADIUS * (0.14 + 0.78 * (i % 4) / 3.0);
    float angle = TWO_PI * i / count;

    noFill();
    stroke(255, 215, 70, 175);
    strokeWeight(1.6);
    beginShape();
    for (int j = 0; j <= 44; j++) {
      float xRatio = j / 44.0;
      float x = map(xRatio, 0, 1, -PIPE_LENGTH * 0.49, PIPE_LENGTH * 0.49);
      float rEff = r;
      if (developingFlow) {
        rEff = r * (1.0 - 0.08 * pipeBoundaryLayerRatio(xRatio) * sin(PI * r / PIPE_RADIUS));
      }
      float y = rEff * cos(angle);
      float z = rEff * sin(angle);
      if (flowType == FLOW_TURBULENT && !steadyFlow) {
        float amp = 3.5 * sin(PI * r / PIPE_RADIUS);
        y += amp * sin(simulationTime * 4.0 + x * 0.032 + i);
        z += amp * cos(simulationTime * 3.4 + x * 0.028 + i);
      }
      vertex(x, y, z);
    }
    endShape();
  }
}

void drawPipeStreakline() {
  if (pipeStreak.size() < 2) {
    return;
  }
  noFill();
  stroke(255, 75, 135, 235);
  strokeWeight(3.0);
  beginShape();
  for (int i = 0; i < pipeStreak.size(); i++) {
    StreakNode s = pipeStreak.get(i);
    vertex(s.x, s.rad * cos(s.angle), s.rad * sin(s.angle));
  }
  endShape();
}

void drawPipeMolecules() {
  float uRefMax = max(0.05, 2.0 * meanVelocity);

  // Pathline ribbons and velocity traces (unlit for sharp readability).
  noLights();
  for (int i = 0; i < PIPE_PARTICLE_COUNT; i++) {
    Particle p = pipeParticles[i];
    PVector pos = p.pipePosition();
    int pCol = speedColor(p.velocity, uRefMax, 245);

    if (showPathlines && p.trail.size() > 1) {
      int pr = (pCol >> 16) & 0xFF;
      int pg = (pCol >> 8)  & 0xFF;
      int pb = pCol & 0xFF;
      noFill();
      stroke(pr, pg, pb, 145);
      strokeWeight(1.5);
      beginShape();
      for (int j = 0; j < p.trail.size(); j++) {
        PVector v = p.trail.get(j);
        vertex(v.x, v.y, v.z);
      }
      endShape();
    }

    if (showTraces) {
      float len = constrain(map(p.velocity, 0, uRefMax, 4, 44), 4, 44);
      stroke((pCol >> 16) & 0xFF, (pCol >> 8) & 0xFF, pCol & 0xFF, 215);
      strokeWeight(1.9);
      line(pos.x - len, pos.y, pos.z, pos.x, pos.y, pos.z);
      drawArrow3D(pos.x, pos.y, pos.z, 5.2);
    }
  }

  // Lit 3D particle spheres using single retained PShape.
  enableSceneLights();
  noStroke();
  for (int i = 0; i < PIPE_PARTICLE_COUNT; i++) {
    Particle p = pipeParticles[i];
    PVector pos = p.pipePosition();
    int pCol = speedColor(p.velocity, uRefMax, 255);

    pushMatrix();
    translate(pos.x, pos.y, pos.z);
    fill(pCol);
    shape(particleSphere);
    popMatrix();
  }
  noLights();
}

// ------------------------------ FLAT PLATE SCENE ----------------------------

void drawPlateScene() {
  drawPlateGeometry();
  noLights();

  if (showProfileSurface) {
    drawPlateBoundaryLayerSurface();
  }
  if (showVectors) {
    drawPlateVectors();
  }
  if (showStreamlines) {
    drawPlateStreamlines();
  }
  if (showStreakline) {
    drawPlateStreakline();
  }
  if (showParticles) {
    drawPlateMolecules();
  }
}

void drawPlateGeometry() {
  enableSceneLights();
  pushMatrix();
  translate(0, 2.0, 0);
  noStroke();
  fill(135, 150, 170);
  box(PLATE_LENGTH, 4.0, PLATE_HALF_SPAN * 2.0);
  popMatrix();
  noLights();

  // Leading-edge highlight and center datum line on top wall (y = 0).
  stroke(245, 195, 95);
  strokeWeight(2.5);
  line(-PLATE_LENGTH * 0.5, 0, -PLATE_HALF_SPAN, -PLATE_LENGTH * 0.5, 0, PLATE_HALF_SPAN);

  stroke(220, 230, 240, 110);
  strokeWeight(1.5);
  line(-PLATE_LENGTH * 0.5, 0, 0, PLATE_LENGTH * 0.5, 0, 0);

  // Free-stream reference line.
  stroke(80, 220, 255, 120);
  strokeWeight(1.2);
  line(-PLATE_LENGTH * 0.5, -PLATE_HALF_SPAN, 0, PLATE_LENGTH * 0.5, -PLATE_HALF_SPAN, 0);
}

void drawPlateBoundaryLayerSurface() {
  int xSteps = 44;
  float uRefMax = max(0.05, meanVelocity);

  // 1. 3D curved boundary-layer limit surface delta(x) across plate span.
  for (int i = 0; i < xSteps; i++) {
    float x1 = map(i, 0, xSteps, -PLATE_LENGTH * 0.5, PLATE_LENGTH * 0.5);
    float x2 = map(i + 1, 0, xSteps, -PLATE_LENGTH * 0.5, PLATE_LENGTH * 0.5);

    float xr1 = constrain((x1 + PLATE_LENGTH * 0.5) / PLATE_LENGTH, 0.002, 1.0);
    float xr2 = constrain((x2 + PLATE_LENGTH * 0.5) / PLATE_LENGTH, 0.002, 1.0);

    float b1 = plateTurbulentBlend(xr1);
    float b2 = plateTurbulentBlend(xr2);

    float d1 = plateBoundaryThicknessVis(x1, b1);
    float d2 = plateBoundaryThicknessVis(x2, b2);

    int c1 = lerpColor(color(45, 185, 255, 118), color(75, 235, 130, 128), b1);
    int c2 = lerpColor(color(45, 185, 255, 118), color(75, 235, 130, 128), b2);

    noStroke();
    beginShape(QUAD_STRIP);
    fill(c1);
    vertex(x1, -d1, -PLATE_HALF_SPAN);
    vertex(x1, -d1,  PLATE_HALF_SPAN);
    fill(c2);
    vertex(x2, -d2, -PLATE_HALF_SPAN);
    vertex(x2, -d2,  PLATE_HALF_SPAN);
    endShape();
  }

  // 2. Center-plane boundary-layer thickness curve delta(x).
  noFill();
  stroke(255, 225, 110, 220);
  strokeWeight(2.2);
  beginShape();
  for (int i = 0; i <= xSteps; i++) {
    float x = map(i, 0, xSteps, -PLATE_LENGTH * 0.5, PLATE_LENGTH * 0.5);
    float xr = constrain((x + PLATE_LENGTH * 0.5) / PLATE_LENGTH, 0.002, 1.0);
    float d = plateBoundaryThicknessVis(x, plateTurbulentBlend(xr));
    vertex(x, -d, 0);
  }
  endShape();

  // 3. Velocity profile curves at 3 axial stations.
  float[] stations = { -PLATE_LENGTH * 0.25, 0.0, PLATE_LENGTH * 0.34 };
  for (int s = 0; s < stations.length; s++) {
    float sx = stations[s];
    stroke(120, 235, 255, 180);
    strokeWeight(1.5);
    line(sx, 0, 0, sx, -PLATE_HALF_SPAN, 0);

    noFill();
    stroke(255);
    strokeWeight(2.0);
    beginShape();
    for (int j = 0; j <= 18; j++) {
      float y = map(j, 0, 18, 0, PLATE_HALF_SPAN);
      float u = plateVelocity(y, sx);
      float len = map(u, 0, uRefMax, 0, 32);
      vertex(sx + len, -y, 0);
    }
    endShape();
  }
}

void drawPlateVectors() {
  float uRefMax = max(0.05, meanVelocity);
  for (int i = 0; i < 8; i++) {
    float x = map(i, 0, 7, -PLATE_LENGTH * 0.44, PLATE_LENGTH * 0.42);
    for (int j = 0; j < 7; j++) {
      float y = j * PLATE_HALF_SPAN / 6.5;
      float u = plateVelocity(y, x);
      float len = map(u, 0, uRefMax, 2, 30);

      stroke(speedColor(u, uRefMax, 225));
      strokeWeight(1.8);
      line(x, -y, 0, x + len, -y, 0);
      if (len > 5) {
        drawArrow3D(x + len, -y, 0, 5.5);
      }
    }
  }
}

void drawPlateStreamlines() {
  for (int i = 1; i <= 7; i++) {
    float y0 = i * PLATE_HALF_SPAN / 7.5;
    noFill();
    stroke(255, 215, 70, 180);
    strokeWeight(1.6);
    beginShape();
    for (int j = 0; j <= 42; j++) {
      float x = map(j, 0, 42, -PLATE_LENGTH * 0.49, PLATE_LENGTH * 0.49);
      float xr = constrain((x + PLATE_LENGTH * 0.5) / PLATE_LENGTH, 0.002, 1.0);
      float blend = plateTurbulentBlend(xr);
      float delta = plateBoundaryThicknessVis(x, blend);
      float dispFactor = lerp(0.344, 0.125, blend);
      float yDeflect = min(
        PLATE_HALF_SPAN * 1.04,
        y0 + dispFactor * delta * constrain(y0 / max(delta, 4.0), 0.15, 1.0)
      );
      if (flowType == FLOW_TURBULENT && !steadyFlow && y0 < delta * 1.3) {
        yDeflect += 2.2 * sin(simulationTime * 4.5 + x * 0.035 + i);
      }
      vertex(x, -yDeflect, 0);
    }
    endShape();
  }
}

void drawPlateStreakline() {
  if (plateStreak.size() < 2) {
    return;
  }
  noFill();
  stroke(255, 75, 135, 235);
  strokeWeight(2.8);
  beginShape();
  for (int i = 0; i < plateStreak.size(); i++) {
    StreakNode s = plateStreak.get(i);
    vertex(s.x, -s.rad, s.zSpan);
  }
  endShape();
}

void drawPlateMolecules() {
  float uRefMax = max(0.05, meanVelocity);

  noLights();
  for (int i = 0; i < PLATE_PARTICLE_COUNT; i++) {
    Particle p = plateParticles[i];
    PVector pos = p.platePosition();
    int pCol = speedColor(p.velocity, uRefMax, 245);

    if (showPathlines && p.trail.size() > 1) {
      int pr = (pCol >> 16) & 0xFF;
      int pg = (pCol >> 8)  & 0xFF;
      int pb = pCol & 0xFF;
      noFill();
      stroke(pr, pg, pb, 145);
      strokeWeight(1.4);
      beginShape();
      for (int j = 0; j < p.trail.size(); j++) {
        PVector v = p.trail.get(j);
        vertex(v.x, v.y, v.z);
      }
      endShape();
    }

    if (showTraces) {
      float len = constrain(map(p.velocity, 0, uRefMax, 4, 38), 4, 38);
      stroke((pCol >> 16) & 0xFF, (pCol >> 8) & 0xFF, pCol & 0xFF, 215);
      strokeWeight(1.9);
      line(pos.x - len, pos.y, pos.z, pos.x, pos.y, pos.z);
      drawArrow3D(pos.x, pos.y, pos.z, 5.2);
    }
  }

  enableSceneLights();
  noStroke();
  for (int i = 0; i < PLATE_PARTICLE_COUNT; i++) {
    Particle p = plateParticles[i];
    PVector pos = p.platePosition();
    int pCol = speedColor(p.velocity, uRefMax, 255);

    pushMatrix();
    translate(pos.x, pos.y, pos.z);
    fill(pCol);
    shape(particleSphere);
    popMatrix();
  }
  noLights();
}

// ------------------------------ FLUID TELEMETRY PHYSICS ---------------------

float pipeReynoldsNumber() {
  return WATER_RHO * meanVelocity * PIPE_DIAMETER_M / WATER_MU;
}

float churchillDarcyFactor() {
  double re = Math.max((double)pipeReynoldsNumber(), 1.0d);
  double epsD = (double)PIPE_ROUGH_M / (double)PIPE_DIAMETER_M;
  double term = Math.pow(7.0 / re, 0.9) + 0.27 * epsD;
  double theta1 = Math.pow(2.457 * Math.log(1.0 / term), 16.0);
  double theta2 = Math.pow(37530.0 / re, 16.0);
  double lamTerm = Math.pow(8.0 / re, 12.0);
  double turbTerm = 1.0 / Math.pow(theta1 + theta2, 1.5);
  return (float)(8.0 * Math.pow(lamTerm + turbTerm, 1.0 / 12.0));
}

float pipeWallShearStress() {
  float f = churchillDarcyFactor();
  return f * WATER_RHO * meanVelocity * meanVelocity / 8.0;
}

float plateReynoldsL() {
  return meanVelocity * PLATE_LENGTH_M / WATER_NU;
}

float plateTrailingDeltaMM() {
  float reL = max(plateReynoldsL(), 10.0);
  if (flowType == FLOW_LAMINAR) {
    return (5.0 * PLATE_LENGTH_M / sqrt(reL)) * 1000.0;
  }
  return (0.37 * PLATE_LENGTH_M / pow(reL, 0.2)) * 1000.0;
}

float plateAvgCf() {
  float reL = max(plateReynoldsL(), 10.0);
  if (flowType == FLOW_LAMINAR) {
    return 1.328 / sqrt(reL);
  }
  if (developingFlow && reL > 500000.0) {
    return max(0.0005, 0.074 / pow(reL, 0.2) - 1742.0 / reL);
  }
  return 0.074 / pow(reL, 0.2);
}

float plateTrailingWallShear() {
  float reL = max(plateReynoldsL(), 10.0);
  float cfLocal = (flowType == FLOW_LAMINAR)
    ? (0.664 / sqrt(reL))
    : (0.0592 / pow(reL, 0.2));
  return cfLocal * 0.5 * WATER_RHO * meanVelocity * meanVelocity;
}

// ------------------------------ HUD & HEADER --------------------------------

void drawHeaderAndLegend() {
  hint(DISABLE_DEPTH_TEST);
  camera();

  float x0 = uiMargin;
  float y0 = uiMargin;

  fill(interfaceWhite);
  textAlign(LEFT, TOP);
  textSize(max(12, 18 * uiScale));
  text("3D FLUID MECHANICS LAB", x0, y0);

  int badgeColor = (flowType == FLOW_LAMINAR) ? color(65, 220, 255) : color(90, 255, 145);
  fill(badgeColor);
  textSize(max(9, 12 * uiScale));
  String modeStr = flowNames[flowType] + " | "
                 + (steadyFlow ? "STEADY" : "UNSTEADY") + " | "
                 + (developingFlow ? "DEVELOPING" : "FULLY DEV") + " | "
                 + ((geometryMode == GEOMETRY_PIPE) ? "PIPE" : "FLAT PLATE");
  text(modeStr, x0, y0 + round(22 * uiScale));

  float ly   = y0 + round(40 * uiScale);
  float lx   = x0;
  float gapL = round(14 * uiScale);
  textSize(max(8, 10 * uiScale));

  fill(80, 225, 255);
  text("Particles/Traces", lx, ly);
  lx += textWidth("Particles/Traces") + gapL;

  fill(255, 215, 70);
  text("Streamlines", lx, ly);
  lx += textWidth("Streamlines") + gapL;

  fill(255, 75, 135);
  text("Streakline Dye", lx, ly);

  hint(ENABLE_DEPTH_TEST);
}

void drawTelemetryHUD() {
  hint(DISABLE_DEPTH_TEST);
  camera();

  float x0 = width - hudWidth - uiMargin;
  float y0 = uiMargin;

  stroke(80, 135, 180, 175);
  strokeWeight(1.2);
  fill(10, 24, 38, 205);
  rect(x0, y0, hudWidth, hudHeight, round(8 * uiScale));

  float pad = round(10 * uiScale);
  float tx  = x0 + pad;
  float ty  = y0 + pad * 0.8;
  float lh  = round(18 * uiScale);

  textAlign(LEFT, TOP);
  textSize(max(9, 11.5 * uiScale));

  if (geometryMode == GEOMETRY_PIPE) {
    float re = pipeReynoldsNumber();
    String physRegime = (re < 2300) ? "LAMINAR" : ((re <= 4000) ? "TRANSITION" : "TURBULENT");

    fill(235, 245, 255);
    text("Pipe Re_D: " + nf(re, 1, 0) + " (" + physRegime + ")", tx, ty);
    text("Mean Velocity: " + nf(meanVelocity, 1, 2) + " m/s", tx, ty + lh);
    text("Darcy f (Churchill): " + nf(churchillDarcyFactor(), 1, 5), tx, ty + 2 * lh);
    text("Developed Wall Shear: " + nf(pipeWallShearStress(), 1, 4) + " Pa", tx, ty + 3 * lh);

    fill(developingFlow ? color(255, 210, 95) : color(135, 220, 255));
    String note = developingFlow
      ? "Entrance region: higher inlet wall shear"
      : ((flowType == FLOW_LAMINAR) ? "Profile: 2 Umean [1 - (r/R)^2]" : "Profile: 1.2245 Umean (1 - r/R)^(1/7)");
    text(note, tx, ty + 4 * lh);
  } else {
    float reL = plateReynoldsL();
    float xCr = (500000.0 * WATER_NU) / max(meanVelocity, 0.05);

    fill(235, 245, 255);
    text("Plate Re_L: " + nf(reL, 1, 0) + " (x_cr=" + nf(xCr, 1, 2) + " m)", tx, ty);
    text("Freestream U_inf: " + nf(meanVelocity, 1, 2) + " m/s", tx, ty + lh);
    text("Trailing BL delta: " + nf(plateTrailingDeltaMM(), 1, 2) + " mm", tx, ty + 2 * lh);
    text("Avg Cf: " + nf(plateAvgCf(), 1, 5) + " | tau_w: " + nf(plateTrailingWallShear(), 1, 3) + " Pa", tx, ty + 3 * lh);

    fill(developingFlow && flowType == FLOW_TURBULENT ? color(90, 255, 145) : color(135, 220, 255));
    String note = (flowType == FLOW_LAMINAR)
      ? "Blasius Laminar BL: delta ~ x^0.5"
      : (developingFlow ? "Mixed BL: Laminar -> Transition -> Turb" : "Tripped Turbulent BL: delta ~ x^0.8");
    text(note, tx, ty + 4 * lh);
  }

  hint(ENABLE_DEPTH_TEST);
}

// ------------------------------ CONTROL DOCK (4 x 5) ------------------------

void drawControlPanel() {
  hint(DISABLE_DEPTH_TEST);
  camera();

  // Row 0: Flow Regime & Time State + Pause
  drawRowButton(0, 0, "LAMINAR",   flowType == FLOW_LAMINAR,   color(20, 140, 190));
  drawRowButton(0, 1, "TURBULENT", flowType == FLOW_TURBULENT, color(30, 160, 100));
  drawRowButton(0, 2, "STEADY",    steadyFlow,                 color(30, 120, 160));
  drawRowButton(0, 3, "UNSTEADY",  !steadyFlow,                color(190, 115, 35));
  drawRowButton(0, 4, simulationRunning ? "PAUSE" : "PLAY", !simulationRunning, color(190, 115, 35));

  // Row 1: Development & Geometry + Reset
  drawRowButton(1, 0, "DEVELOPING", developingFlow,              color(45, 135, 165));
  drawRowButton(1, 1, "FULLY DEV",  !developingFlow,             color(45, 135, 165));
  drawRowButton(1, 2, "PIPE",       geometryMode == GEOMETRY_PIPE,  color(45, 135, 165));
  drawRowButton(1, 3, "FLAT PLATE", geometryMode == GEOMETRY_PLATE, color(45, 135, 165));
  drawRowButton(1, 4, "RESET",      false,                       color(150, 75, 75));

  // Row 2: Visual Layers + Reset View
  drawRowButton(2, 0, showParticles ? "PARTICLES ON" : "PARTICLES OFF", showParticles, color(30, 135, 160));
  drawRowButton(2, 1, showTraces    ? "TRACES ON"    : "TRACES OFF",    showTraces,    color(30, 135, 160));
  drawRowButton(2, 2, showVectors   ? "VECTORS ON"   : "VECTORS OFF",   showVectors,   color(30, 135, 160));
  drawRowButton(2, 3, showProfileSurface ? "SURFACE ON" : "SURFACE OFF", showProfileSurface, color(30, 135, 160));
  drawRowButton(2, 4, "RESET VIEW", false, color(60, 90, 130));

  // Row 3: Flow Lines & Speed
  drawRowButton(3, 0, showStreamlines ? "STREAM ON" : "STREAM OFF", showStreamlines, color(160, 135, 40));
  drawRowButton(3, 1, showPathlines   ? "PATH ON"   : "PATH OFF",   showPathlines,   color(30, 135, 160));
  drawRowButton(3, 2, showStreakline  ? "STREAK ON" : "STREAK OFF", showStreakline,  color(160, 65, 100));
  drawRowButton(3, 3, "SPEED -", false, color(60, 90, 130));
  drawRowButton(3, 4, "SPEED +", false, color(60, 90, 130));

  hint(ENABLE_DEPTH_TEST);
}

void drawRowButton(int row, int col, String label, boolean active, int activeCol) {
  int bx = uiMargin + col * (btnWidth + uiGap);
  int by = dockTopY + row * (btnHeight + uiGap);

  stroke(active ? color(255) : color(85, 118, 150));
  strokeWeight(active ? 1.5 : 1.0);
  fill(active ? activeCol : color(26, 40, 58));
  rect(bx, by, btnWidth, btnHeight, round(6 * uiScale));

  fill(245);
  textAlign(CENTER, CENTER);
  textSize(max(8, 10.5 * uiScale));
  text(label, bx + btnWidth * 0.5, by + btnHeight * 0.5);
}

// ------------------------------ TOUCH & MOUSE INPUT -------------------------

void mousePressed() {
  previousTouchX = mouseX;
  previousTouchY = mouseY;

  if (mouseY < dockTopY - uiGap) {
    rotating = true;
    return;
  }

  rotating = false;

  int hitRow = -1;
  int hitCol = -1;

  for (int r = 0; r < DOCK_ROWS; r++) {
    int by = dockTopY + r * (btnHeight + uiGap);
    if (mouseY >= by && mouseY <= by + btnHeight) {
      hitRow = r;
      break;
    }
  }

  for (int c = 0; c < DOCK_COLS; c++) {
    int bx = uiMargin + c * (btnWidth + uiGap);
    if (mouseX >= bx && mouseX <= bx + btnWidth) {
      hitCol = c;
      break;
    }
  }

  if (hitRow < 0 || hitCol < 0) {
    return;
  }

  if (hitRow == 0) {
    if (hitCol == 0) flowType = FLOW_LAMINAR;
    if (hitCol == 1) flowType = FLOW_TURBULENT;
    if (hitCol == 2) steadyFlow = true;
    if (hitCol == 3) steadyFlow = false;
    if (hitCol == 4) simulationRunning = !simulationRunning;
  } else if (hitRow == 1) {
    if (hitCol == 0) developingFlow = true;
    if (hitCol == 1) developingFlow = false;
    if (hitCol == 2) { geometryMode = GEOMETRY_PIPE;  initializeSimulation(); }
    if (hitCol == 3) { geometryMode = GEOMETRY_PLATE; initializeSimulation(); }
    if (hitCol == 4) initializeSimulation();
  } else if (hitRow == 2) {
    if (hitCol == 0) showParticles = !showParticles;
    if (hitCol == 1) showTraces = !showTraces;
    if (hitCol == 2) showVectors = !showVectors;
    if (hitCol == 3) showProfileSurface = !showProfileSurface;
    if (hitCol == 4) { rotationY = -0.34; rotationX = -0.22; }
  } else if (hitRow == 3) {
    if (hitCol == 0) showStreamlines = !showStreamlines;
    if (hitCol == 1) showPathlines = !showPathlines;
    if (hitCol == 2) showStreakline = !showStreakline;
    if (hitCol == 3) meanVelocity = max(0.10, round((meanVelocity - 0.10) * 10.0) / 10.0);
    if (hitCol == 4) meanVelocity = min(5.00, round((meanVelocity + 0.10) * 10.0) / 10.0);
  }
}

void mouseDragged() {
  if (!rotating) {
    return;
  }
  rotationY += (mouseX - previousTouchX) * 0.007;
  rotationX = constrain(rotationX - (mouseY - previousTouchY) * 0.007, -1.25, 1.25);

  previousTouchX = mouseX;
  previousTouchY = mouseY;
}

void mouseReleased() {
  rotating = false;
}

// ------------------------------ DATA CLASSES --------------------------------

class StreakNode {
  float x;
  float rad;
  float angle;
  float zSpan;
  float seed;

  StreakNode(float x0, float r0, float a0, float z0, float s0) {
    x = x0;
    rad = r0;
    angle = a0;
    zSpan = z0;
    seed = s0;
  }
}

class Particle {
  float x;
  float rad;
  float angle;
  float zSpan;
  float seed;
  float velocity;

  ArrayList<PVector> trail = new ArrayList<PVector>();

  Particle(float x0, float r0, float a0, float z0, float s0) {
    x = x0;
    rad = r0;
    angle = a0;
    zSpan = z0;
    seed = s0;
    velocity = 0.0;
  }

  PVector pipePosition() {
    return new PVector(x, rad * cos(angle), rad * sin(angle));
  }

  PVector platePosition() {
    return new PVector(x, -rad, zSpan);
  }

  void addTrailIfMoved(boolean isPipe, float minStep) {
    PVector pos = isPipe ? pipePosition() : platePosition();
    if (trail.size() > 0) {
      PVector last = trail.get(trail.size() - 1);
      if (PVector.dist(pos, last) < minStep) {
        return;
      }
    }
    trail.add(pos);
    if (trail.size() > MAX_PATH_POINTS) {
      trail.remove(0);
    }
  }

  void clearTrail() {
    trail.clear();
  }
}

// ------------------------------ END -----------------------------------------
