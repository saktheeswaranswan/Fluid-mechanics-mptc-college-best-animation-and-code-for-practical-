
/*
====================================================================
  3D PIPE FLOW LABORATORY
  TRUE TRANSPARENT ROTATIONAL PARABOLOID
  COMPLETE ANDROID APDE PROCESSING JAVA MODE - P3D

  MATERIALS:
  COPPER | STEEL | PVC | CAST IRON

  FLOW:
  LAMINAR | TRANSITION | TURBULENT

  MAIN FEATURES:
  1. Transparent 3D cutaway pipe
  2. True rotational velocity paraboloid
  3. Moving paraboloid along positive X
  4. Yellow middle-plane parabolic intersection
  5. Transparent yellow surface
  6. Surface radial and circumferential wireframe
  7. Velocity vectors attached to paraboloid surface
  8. Vector magnitude proportional to local velocity
  9. Smooth vector growth animation
 10. Blinking red maximum velocity vector
 11. Blinking red side vector
 12. Circular moving base cross-section
 13. Moving fluid particles
 14. Particle velocity vectors
 15. Maximum centre velocity
 16. Zero wall velocity
 17. Material and flow selection
 18. Touch camera rotation
 19. Automatic section reset at outlet

  IMPORTANT GEOMETRY:

  r = radialRatio, from 0 to 1

  X = sectionX + profileLength * rawProfile(r)
  Y = pipeRadius * r * cos(theta)
  Z = pipeRadius * r * sin(theta)

  For laminar flow:

  u = umax * (1-r*r)

  The Z=0 plane intersection is the yellow parabola.

  VECTORS START ON THE 3D SURFACE AND POINT +X.

====================================================================
*/

// ================================================================
// MATERIALS AND FLOW PROFILES
// ================================================================

int MATERIAL_COUNT = 4;
int PROFILE_COUNT = 3;

String[] materials = {
  "COPPER",
  "STEEL",
  "PVC",
  "CAST IRON"
};

float[] roughness = {
  0.0015,
  0.045,
  0.0015,
  0.26
};

String[] profiles = {
  "LAMINAR",
  "TRANSITION",
  "TURBULENT"
};

int materialIndex = 0;
int profileIndex = 0;

// ================================================================
// PIPE DIMENSIONS
// ================================================================

float pipeLength = 620;
float pipeRadius = 95;

float baseVelocity = 2.0;

float maxVelocity = 0;
float minVelocity = 0;

float profileMeanFactor = 1.0;

float transitionBlend = 0.5;

// Length of the 3D velocity surface.

float profileLength = 125;

// ================================================================
// MOVING PARABOLOID
// ================================================================

float sectionX = -pipeLength/2;

float sectionSpeed = 75;

boolean sectionVisible = true;
boolean showSection = true;

float sectionResetTimer = 0;

float sectionResetDelay = 0.4;

// Prevent the surface extending beyond outlet.

float sectionEndX =
  pipeLength/2-profileLength;

// ================================================================
// ANIMATION
// ================================================================

float vectorGrowth = 0;

float vectorGrowthRate = 1.7;

float animationTime = 0;

float frameDelta = 0.016;

int lastFrameTime = 0;

// ================================================================
// DISPLAY SWITCHES
// ================================================================

boolean showParticles = true;
boolean showVectors = true;
boolean showEnvelope = true;

boolean showWireframe = true;

boolean autoRotate = false;

// ================================================================
// CAMERA
// ================================================================

float cameraAngle = -0.35;
float cameraTilt = -0.12;

float zoomValue = 1.0;

boolean dragging = false;

float previousMouseX;
float previousMouseY;

float dragDistance = 0;

// ================================================================
// PARTICLES
// ================================================================

int particleCount = 260;

float[] px = new float[260];
float[] py = new float[260];
float[] pz = new float[260];

float[] particleSpeed = new float[260];

// ================================================================
// FONT
// ================================================================

PFont fontMain;

// ================================================================
// SETUP
// ================================================================

void setup() {

  fullScreen(P3D);

  smooth(4);

  fontMain = createFont(
    "SansSerif",
    22
  );

  textFont(fontMain);

  initializeParticles();

  calculateMaximumVelocity();

  lastFrameTime = millis();

}

// ================================================================
// INITIALIZE PARTICLES
// ================================================================

void initializeParticles() {

  for (int i = 0; i < particleCount; i++) {

    px[i] = random(
      -pipeLength/2,
      pipeLength/2
    );

    float a = random(TWO_PI);

    float r =
      pipeRadius*sqrt(random(0.9));

    py[i] = r*cos(a);

    pz[i] = r*sin(a);

    particleSpeed[i] = 0;

  }

}

// ================================================================
// MAIN DRAW
// ================================================================

void draw() {

  background(5, 10, 24);

  updateTime();

  animationTime += frameDelta;

  if (autoRotate && !dragging) {

    cameraAngle += 0.0015;

  }

  calculateMaximumVelocity();

  lights();

  ambientLight(85, 95, 115);

  directionalLight(
    180, 190, 220,
    -0.4, -0.5, -1
  );

  updateMovingParaboloid();

  pushMatrix();

  translate(
    width/2,
    height*0.53,
    0
  );

  float screenScale = min(
    width/1050.0,
    height/850.0
  );

  scale(
    screenScale*zoomValue
  );

  rotateY(cameraAngle);

  rotateZ(cameraTilt);

  // ------------------------------------------------
  // 1. TRANSPARENT PIPE
  // ------------------------------------------------

  drawOpenPipe();

  // ------------------------------------------------
  // 2. STREAMLINES
  // ------------------------------------------------

  drawStreamlines();

  // ------------------------------------------------
  // 3. FLUID PARTICLES
  // ------------------------------------------------

  if (showParticles) {

    updateAndDrawParticles();

  }

  // ------------------------------------------------
  // 4. MOVING BASE CROSS-SECTION
  // ------------------------------------------------

  if (showSection && sectionVisible) {

    drawMovingCrossSection();

  }

  // ------------------------------------------------
  // 5. TRANSPARENT 3D PARABOLOID
  // ------------------------------------------------

  if (
    showSection &&
    sectionVisible &&
    showEnvelope
  ) {

    // First draw translucent surface.

    drawTransparentParaboloid();

    // Then draw surface mesh.

    if (showWireframe) {

      drawParaboloidWireframe();

    }

    // Exact middle-plane intersection.

    drawMiddleParabolicCut();

  }

  // ------------------------------------------------
  // 6. VELOCITY VECTORS
  // ------------------------------------------------

  if (showVectors) {

    drawVelocityReferenceVectors();

    if (showParticles) {

      drawMovingVelocityVectors();

    }

    if (
      showSection &&
      sectionVisible &&
      showEnvelope
    ) {

      // Vectors follow the curved surface.

      drawSurfaceVelocityVectors();

      // Blinking red centre and side arrows.

      drawBlinkingRedVectors();

    }

  }

  popMatrix();

  drawHUD();

}

// ================================================================
// FRAME TIME
// ================================================================

void updateTime() {

  int now = millis();

  frameDelta =
    (now-lastFrameTime)/1000.0;

  frameDelta = constrain(
    frameDelta,
    0.001,
    0.04
  );

  lastFrameTime = now;

}

// ================================================================
// MOVING PARABOLOID UPDATE
// ================================================================

void updateMovingParaboloid() {

  if (!sectionVisible) {

    sectionResetTimer -= frameDelta;

    if (sectionResetTimer <= 0) {

      sectionX = -pipeLength/2;

      sectionVisible = true;

      vectorGrowth = 0;

    }

    return;

  }

  // Move entire assembly downstream.

  sectionX += sectionSpeed*frameDelta;

  // Smoothly reveal the paraboloid and vectors.

  vectorGrowth +=
    vectorGrowthRate*frameDelta;

  vectorGrowth = constrain(
    vectorGrowth,
    0,
    1
  );

  // Hide when the complete assembly reaches outlet.

  if (sectionX >= sectionEndX) {

    sectionX = sectionEndX;

    sectionVisible = false;

    sectionResetTimer =
      sectionResetDelay;

  }

}

// ================================================================
// SMOOTH STEP
// ================================================================

float smoothStep(float value) {

  float t = constrain(
    value,
    0,
    1
  );

  return t*t*(3.0-2.0*t);

}

// ================================================================
// VELOCITY PROFILE MATHEMATICS
// ================================================================

// r = 0 : centre
// r = 1 : wall

float rawProfile(float r) {

  r = constrain(r, 0, 1);

  if (profileIndex == 0) {

    // Exact laminar parabola.

    return 1.0-r*r;

  }

  if (profileIndex == 1) {

    // Illustrative transition profile.

    float laminar =
      1.0-r*r;

    float turbulent = pow(
      max(0.0,1.0-r),
      1.0/7.0
    );

    return
      laminar*(1.0-transitionBlend)
      +
      turbulent*transitionBlend;

  }

  // Turbulent 1/7 power law.

  return pow(
    max(0.0,1.0-r),
    1.0/7.0
  );

}

// ================================================================
// MEAN VELOCITY AND MAXIMUM VELOCITY
// ================================================================

void calculateMaximumVelocity() {

  int steps = 400;

  float integral = 0;

  for (int i = 0; i < steps; i++) {

    float r =
      (i+0.5)/float(steps);

    integral += rawProfile(r)*r;

  }

  float meanShape =
    2.0*integral/steps;

  profileMeanFactor =
    max(0.001,meanShape);

  // baseVelocity represents mean velocity.

  maxVelocity =
    baseVelocity/profileMeanFactor;

  minVelocity = 0;

}

// ================================================================
// LOCAL VELOCITY
// ================================================================

float calculateVelocity(float r) {

  return
    maxVelocity*rawProfile(r);

}

// ================================================================
// PARABOLOID SURFACE X POSITION
// ================================================================

// Every surface position uses the same velocity profile.
//
// The growth parameter makes the complete surface
// appear gradually from the moving base section.

float surfaceX(float r) {

  float growth =
    smoothStep(vectorGrowth);

  return
    sectionX+
    profileLength*rawProfile(r)*growth;

}

// ================================================================
// PARABOLOID SURFACE POINT
// ================================================================

PVector surfacePoint(
  float r,
  float angle
) {

  float x = surfaceX(r);

  float y =
    pipeRadius*r*cos(angle);

  float z =
    pipeRadius*r*sin(angle);

  return new PVector(x,y,z);

}

// ================================================================
// OPEN TOP TRANSPARENT PIPE
// ================================================================

void drawOpenPipe() {

  int segments = 100;

  float startAngle =
    HALF_PI+0.55;

  float endAngle =
    TWO_PI+HALF_PI-0.55;

  // Transparent pipe shell.

  noStroke();

  fill(55,145,220,22);

  beginShape(QUAD_STRIP);

  for (int i = 0; i <= segments; i++) {

    float a = lerp(
      startAngle,
      endAngle,
      i/float(segments)
    );

    float y = pipeRadius*cos(a);

    float z = pipeRadius*sin(a);

    vertex(
      -pipeLength/2,
      y,
      z
    );

    vertex(
      pipeLength/2,
      y,
      z
    );

  }

  endShape();

  // Longitudinal structural lines.

  stroke(100,190,255,150);

  strokeWeight(2);

  for (int i = 0; i <= segments; i += 20) {

    float a = lerp(
      startAngle,
      endAngle,
      i/float(segments)
    );

    float y = pipeRadius*cos(a);

    float z = pipeRadius*sin(a);

    line(
      -pipeLength/2,y,z,
      pipeLength/2,y,z
    );

  }

  // Open edges.

  stroke(255,180,70,210);

  strokeWeight(3);

  for (int side = 0; side < 2; side++) {

    float a =
      side == 0 ? startAngle : endAngle;

    float y = pipeRadius*cos(a);

    float z = pipeRadius*sin(a);

    line(
      -pipeLength/2,y,z,
      pipeLength/2,y,z
    );

  }

  drawFullRing(-pipeLength/2);

  drawFullRing(pipeLength/2);

  // Pipe centreline.

  stroke(255,255,255,90);

  strokeWeight(1);

  line(
    -pipeLength/2,0,0,
    pipeLength/2,0,0
  );

}

// ================================================================
// PIPE END RING
// ================================================================

void drawFullRing(float x) {

  noFill();

  stroke(110,200,255,200);

  strokeWeight(3);

  beginShape();

  for (int i = 0; i <= 120; i++) {

    float a =
      TWO_PI*i/120.0;

    vertex(
      x,
      pipeRadius*cos(a),
      pipeRadius*sin(a)
    );

  }

  endShape();

}

// ================================================================
// STREAMLINES
// ================================================================

void drawStreamlines() {

  strokeWeight(1.1);

  for (int j = 0; j < 7; j++) {

    float r =
      pipeRadius*(0.12+j*0.12);

    for (int k = 0; k < 12; k++) {

      float a =
        TWO_PI*k/12.0;

      float y = r*cos(a);

      float z = r*sin(a);

      stroke(30,155,255,95);

      line(
        -pipeLength/2,y,z,
        pipeLength/2,y,z
      );

    }

  }

}

// ================================================================
// PARTICLE ANIMATION
// ================================================================

void updateAndDrawParticles() {

  noStroke();

  sphereDetail(5);

  for (int i = 0; i < particleCount; i++) {

    float radius = sqrt(
      py[i]*py[i]+pz[i]*pz[i]
    );

    float ratio =
      radius/pipeRadius;

    float velocity =
      calculateVelocity(ratio);

    particleSpeed[i] = velocity;

    // Downstream particle movement.

    px[i] +=
      velocity*8.0*frameDelta;

    if (px[i] > pipeLength/2) {

      px[i] = -pipeLength/2;

    }

    // Particle colour.

    if (ratio < 0.15) {

      fill(255,225,30);

    } else if (ratio < 0.65) {

      fill(30,220,255);

    } else {

      fill(100,130,255);

    }

    pushMatrix();

    translate(
      px[i],
      py[i],
      pz[i]
    );

    sphere(3.5);

    popMatrix();

  }

}

// ================================================================
// PARTICLE VELOCITY VECTORS
// ================================================================

void drawMovingVelocityVectors() {

  for (int i = 0; i < particleCount; i += 10) {

    float radius = sqrt(
      py[i]*py[i]+pz[i]*pz[i]
    );

    float ratio =
      radius/pipeRadius;

    float velocity =
      calculateVelocity(ratio);

    if (velocity < 0.02) continue;

    float targetLength =
      48.0*velocity/maxVelocity;

    float wave =
      0.80+
      0.20*sin(
        animationTime*1.4-px[i]*0.01
      );

    stroke(0,255,200,220);

    strokeWeight(2);

    drawArrowX(
      px[i],
      py[i],
      pz[i],
      targetLength*wave
    );

  }

}

// ================================================================
// MOVING BASE CROSS-SECTION
// ================================================================

void drawMovingCrossSection() {

  float x = sectionX;

  // Outer circle.

  noFill();

  stroke(255,255,255,235);

  strokeWeight(4);

  beginShape();

  for (int i = 0; i <= 120; i++) {

    float a =
      TWO_PI*i/120.0;

    vertex(
      x,
      pipeRadius*cos(a),
      pipeRadius*sin(a)
    );

  }

  endShape();

  // Internal radial guide rings.

  for (int j = 1; j <= 4; j++) {

    float r =
      pipeRadius*j/4.0;

    stroke(70,180,255,130);

    strokeWeight(1);

    beginShape();

    for (int k = 0; k <= 100; k++) {

      float a =
        TWO_PI*k/100.0;

      vertex(
        x,
        r*cos(a),
        r*sin(a)
      );

    }

    endShape();

  }

  // Radial guide lines.

  stroke(100,200,255,110);

  for (int i = 0; i < 16; i++) {

    float a =
      TWO_PI*i/16.0;

    line(
      x,0,0,
      x,
      pipeRadius*cos(a),
      pipeRadius*sin(a)
    );

  }

  // Base centre marker.

  stroke(255,255,0);

  strokeWeight(7);

  point(x,0,0);

}

// ================================================================
// TRANSPARENT 3D PARABOLOID SURFACE
// ================================================================

// This is a rotational surface.
//
// Each ring has its own axial X coordinate.
//
// For laminar flow:
//
// X = sectionX + L(1-r*r)
//
// Y = R*r*cos(theta)
//
// Z = R*r*sin(theta)
//
// The surface is transparent so that particles,
// vectors and wireframe remain visible.

void drawTransparentParaboloid() {

  int radialSteps = 40;

  int angularSteps = 100;

  noStroke();

  // Translucent yellow material.

  fill(
    255,
    205,
    25,
    48
  );

  for (int k = 0; k < angularSteps; k++) {

    float a0 =
      TWO_PI*k/angularSteps;

    float a1 =
      TWO_PI*(k+1)/angularSteps;

    beginShape(TRIANGLE_STRIP);

    for (int j = 0; j <= radialSteps; j++) {

      float r =
        j/float(radialSteps);

      PVector p0 =
        surfacePoint(r,a0);

      PVector p1 =
        surfacePoint(r,a1);

      vertex(p0.x,p0.y,p0.z);

      vertex(p1.x,p1.y,p1.z);

    }

    endShape();

  }

}

// ================================================================
// PARABOLOID WIRE FRAME
// ================================================================

// Circumferential rings.

void drawParaboloidWireframe() {

  int angularSteps = 100;

  int radialSteps = 32;

  noFill();

  stroke(255,225,35,165);

  strokeWeight(1.1);

  // Radial circles.

  for (int j = 1; j <= 12; j++) {

    float r = j/12.0;

    beginShape();

    for (int k = 0; k <= angularSteps; k++) {

      float a =
        TWO_PI*k/angularSteps;

      PVector p =
        surfacePoint(r,a);

      vertex(p.x,p.y,p.z);

    }

    endShape();

  }

  // Meridional curves.

  stroke(255,190,20,175);

  strokeWeight(1.2);

  for (int k = 0; k < 20; k++) {

    float a =
      TWO_PI*k/20.0;

    beginShape();

    for (int j = 0; j <= radialSteps; j++) {

      float r =
        j/float(radialSteps);

      PVector p =
        surfacePoint(r,a);

      vertex(p.x,p.y,p.z);

    }

    endShape();

  }

}

// ================================================================
// TRUE MIDDLE CUT-SECTION OF THE PARABOLOID
// ================================================================

// This curve is the exact intersection of:
//
// 1. The 3D rotational surface.
// 2. The middle plane Z = 0.
//
// It is not an independent 2D graph.
//
// The upper and lower halves of the yellow curve
// are symmetrical about the pipe centreline.

void drawMiddleParabolicCut() {

  int steps = 160;

  float growth =
    smoothStep(vectorGrowth);

  // Faint middle-plane guide.

  stroke(255,255,255,45);

  strokeWeight(1);

  line(
    sectionX,
    -pipeRadius,
    0,
    sectionX,
    pipeRadius,
    0
  );

  // Main yellow intersection curve.

  noFill();

  stroke(255,235,20,255);

  strokeWeight(5);

  beginShape();

  for (int i = 0; i <= steps; i++) {

    float y = map(
      i,
      0,
      steps,
      -pipeRadius,
      pipeRadius
    );

    float r =
      abs(y)/pipeRadius;

    float x =
      sectionX+
      profileLength*
      rawProfile(r)*
      growth;

    vertex(x,y,0);

  }

  endShape();

  // Centre maximum marker.

  stroke(255,255,255);

  strokeWeight(5);

  point(
    sectionX+profileLength*growth,
    0,
    0
  );

  // Upper and lower wall markers.

  stroke(255,130,30);

  strokeWeight(7);

  point(sectionX,-pipeRadius,0);

  point(sectionX,pipeRadius,0);

  // Highlight the middle cut plane at the centre.

  stroke(255,230,40,180);

  strokeWeight(2);

  line(
    sectionX+profileLength*growth,
    -pipeRadius,
    0,
    sectionX+profileLength*growth,
    pipeRadius,
    0
  );

}

// ================================================================
// SURFACE-ATTACHED VELOCITY VECTORS
// ================================================================

// IMPORTANT CORRECTION:
//
// Vector origins are calculated using surfacePoint().
//
// Therefore each vector rises and falls with the
// actual 3D paraboloid.
//
// Arrow length represents local velocity.
//
// All arrows point in the downstream +X direction.

void drawSurfaceVelocityVectors() {

  int radialLayers = 7;

  int angularCount = 16;

  float growth =
    smoothStep(vectorGrowth);

  for (int j = 1; j <= radialLayers; j++) {

    float r =
      j/float(radialLayers);

    float velocity =
      calculateVelocity(r);

    float normalized =
      velocity/maxVelocity;

    if (normalized < 0.015) continue;

    // Magnitude increases toward centre.

    float targetLength =
      62.0*normalized;

    // Smooth vector animation.

    float wave =
      0.88+
      0.12*sin(
        animationTime*1.5-r*3.0
      );

    float arrowLength =
      targetLength*growth*wave;

    for (int k = 0; k < angularCount; k++) {

      float a =
        TWO_PI*k/angularCount;

      // Vector base lies ON the paraboloid.

      PVector p =
        surfacePoint(r,a);

      if (r > 0.96) {

        stroke(255,140,50,190);

        strokeWeight(1.2);

      } else {

        stroke(0,255,190,230);

        strokeWeight(2);

      }

      drawArrowX(
        p.x,
        p.y,
        p.z,
        arrowLength
      );

    }

  }

}

// ================================================================
// BLINKING RED MAXIMUM AND SIDE VECTORS
// ================================================================

// Red arrow 1: centre maximum velocity.
//
// Red arrow 2: a side vector attached to the
// paraboloid at a small radial distance.
//
// Both arrows blink together.

void drawBlinkingRedVectors() {

  boolean blink =
    ((millis()/350)%2 == 0);

  if (!blink) return;

  float growth =
    smoothStep(vectorGrowth);

  // ------------------------------------------------
  // CENTRE MAXIMUM VECTOR
  // ------------------------------------------------

  float centreX =
    surfaceX(0);

  stroke(255,0,0);

  strokeWeight(7);

  drawArrowX(
    centreX,
    0,
    0,
    95*growth
  );

  // Bright apex point.

  pushMatrix();

  translate(
    centreX,
    0,
    0
  );

  noStroke();

  fill(255,0,0);

  sphereDetail(8);

  sphere(7);

  popMatrix();

  // ------------------------------------------------
  // RED SIDE VECTOR
  // ------------------------------------------------

  float sideR = 0.28;

  float sideAngle = HALF_PI;

  PVector side =
    surfacePoint(
      sideR,
      sideAngle
    );

  float sideVelocity =
    calculateVelocity(sideR);

  float sideLength =
    70.0*
    sideVelocity/maxVelocity*
    growth;

  stroke(255,35,35);

  strokeWeight(5);

  drawArrowX(
    side.x,
    side.y,
    side.z,
    sideLength
  );

  // Side indicator sphere.

  pushMatrix();

  translate(
    side.x,
    side.y,
    side.z
  );

  noStroke();

  fill(255,25,25);

  sphere(5);

  popMatrix();

}

// ================================================================
// REFERENCE MAXIMUM AND MINIMUM VECTORS
// ================================================================

void drawVelocityReferenceVectors() {

  // Maximum centre reference.

  stroke(255,220,0);

  strokeWeight(4);

  drawArrowX(
    -pipeLength/2+30,
    0,
    0,
    75
  );

  // Minimum wall reference.

  stroke(255,120,50);

  strokeWeight(5);

  point(
    -pipeLength/2+30,
    pipeRadius,
    0
  );

}

// ================================================================
// POSITIVE X DIRECTION ARROW
// ================================================================

void drawArrowX(
  float x,
  float y,
  float z,
  float lengthValue
) {

  if (lengthValue <= 0.5) return;

  float endX =
    x+lengthValue;

  // Shaft.

  line(
    x,y,z,
    endX,y,z
  );

  // Arrowhead size.

  float head = min(
    9,
    lengthValue*0.35
  );

  // Top wing.

  line(
    endX,y,z,
    endX-head,
    y+head*0.6,
    z
  );

  // Bottom wing.

  line(
    endX,y,z,
    endX-head,
    y-head*0.6,
    z
  );

  // Front depth wing.

  line(
    endX,y,z,
    endX-head,
    y,
    z+head*0.6
  );

  // Rear depth wing.

  line(
    endX,y,z,
    endX-head,
    y,
    z-head*0.6
  );

}

// ================================================================
// HUD
// ================================================================

void drawHUD() {

  hint(DISABLE_DEPTH_TEST);

  camera();

  noLights();

  textAlign(LEFT);

  textSize(18);

  fill(255);

  text(
    "3D PIPE FLOW - PARABOLOID LAB",
    15,
    27
  );

  textSize(13);

  fill(70,210,255);

  text(
    "MATERIAL: "+materials[materialIndex],
    15,
    53
  );

  text(
    "ROUGHNESS: "+
    nf(roughness[materialIndex],1,4),
    15,
    74
  );

  fill(255,220,40);

  text(
    "FLOW: "+profiles[profileIndex],
    15,
    100
  );

  fill(255);

  text(
    "MEAN: "+nf(baseVelocity,1,3)+" m/s",
    15,
    125
  );

  text(
    "MAX: "+nf(maxVelocity,1,3)+" m/s",
    15,
    150
  );

  fill(255,140,50);

  text(
    "WALL MIN: 0.000 m/s",
    15,
    175
  );

  fill(255,45,45);

  text(
    "CENTRE MAX: "+nf(maxVelocity,1,3)+" m/s",
    15,
    200
  );

  fill(0,255,190);

  text(
    "DIRECTION: +X  --->",
    15,
    225
  );

  fill(255,225,30);

  text(
    "TRANSPARENT 3D PARABOLOID: ON",
    15,
    250
  );

  text(
    "MIDDLE CUT: Z = 0",
    15,
    275
  );

  fill(255,50,50);

  text(
    "RED VECTOR: BLINKING MAXIMUM",
    15,
    300
  );

  fill(255);

  if (sectionVisible) {

    text(
      "SECTION: MOVING DOWNSTREAM",
      15,
      325
    );

  } else {

    text(
      "SECTION: RESETTING AT INLET",
      15,
      325
    );

  }

  // Bottom control instructions.

  textSize(12);

  fill(220);

  text(
    "DRAG = ROTATE CAMERA",
    15,
    height-113
  );

  text(
    "TOP LEFT = MATERIAL",
    15,
    height-91
  );

  text(
    "TOP RIGHT = FLOW",
    15,
    height-69
  );

  text(
    "BOTTOM LEFT = PARTICLES",
    15,
    height-47
  );

  text(
    "BOTTOM CENTRE = VECTORS",
    15,
    height-25
  );

  text(
    "BOTTOM RIGHT = SECTION / ROTATION",
    15,
    height-8
  );

  // Touch regions.

  noFill();

  stroke(100,190,255,150);

  strokeWeight(2);

  rect(
    5,35,
    190,65,
    8
  );

  rect(
    width-195,35,
    190,65,
    8
  );

  hint(ENABLE_DEPTH_TEST);

}

// ================================================================
// CAMERA TOUCH INPUT
// ================================================================

void mousePressed() {

  previousMouseX = mouseX;

  previousMouseY = mouseY;

  dragDistance = 0;

  dragging = true;

}

// ================================================================
// CAMERA DRAG
// ================================================================

void mouseDragged() {

  if (!dragging) return;

  float dx =
    mouseX-previousMouseX;

  float dy =
    mouseY-previousMouseY;

  dragDistance +=
    abs(dx)+abs(dy);

  cameraAngle += dx*0.008;

  cameraTilt += dy*0.006;

  cameraTilt = constrain(
    cameraTilt,
    -1.2,
    1.2
  );

  previousMouseX = mouseX;

  previousMouseY = mouseY;

}

// ================================================================
// TOUCH RELEASE
// ================================================================

void mouseReleased() {

  dragging = false;

  if (dragDistance < 15) {

    handleTouchControls();

  }

}

// ================================================================
// TOUCH CONTROLS
// ================================================================

void handleTouchControls() {

  // MATERIAL.

  if (
    mouseY > 35 &&
    mouseY < 100 &&
    mouseX < width/2
  ) {

    materialIndex++;

    materialIndex %= MATERIAL_COUNT;

    return;

  }

  // FLOW PROFILE.

  if (
    mouseY > 35 &&
    mouseY < 100 &&
    mouseX >= width/2
  ) {

    profileIndex++;

    profileIndex %= PROFILE_COUNT;

    calculateMaximumVelocity();

    return;

  }

  // BOTTOM BUTTONS.

  if (mouseY > height-115) {

    if (mouseX < width/4) {

      showParticles = !showParticles;

    }

    else if (mouseX < width/2) {

      showVectors = !showVectors;

    }

    else if (mouseX < 3*width/4) {

      showSection = !showSection;

    }

    else {

      autoRotate = !autoRotate;

    }

  }

}

// ================================================================
// KEYBOARD CONTROLS
// ================================================================

void keyPressed() {

  if (key == 'm' || key == 'M') {

    materialIndex =
      (materialIndex+1)%MATERIAL_COUNT;

  }

  if (key == 'f' || key == 'F') {

    profileIndex =
      (profileIndex+1)%PROFILE_COUNT;

    calculateMaximumVelocity();

  }

  if (key == 'p' || key == 'P') {

    showParticles = !showParticles;

  }

  if (key == 'v' || key == 'V') {

    showVectors = !showVectors;

  }

  if (key == 's' || key == 'S') {

    showSection = !showSection;

  }

  if (key == 'e' || key == 'E') {

    showEnvelope = !showEnvelope;

  }

  if (key == 'w' || key == 'W') {

    showWireframe = !showWireframe;

  }

  if (key == 'r' || key == 'R') {

    autoRotate = !autoRotate;

  }

  if (key == '+' || key == '=') {

    zoomValue *= 1.1;

    zoomValue = min(
      zoomValue,
      2.5
    );

  }

  if (key == '-') {

    zoomValue *= 0.9;

    zoomValue = max(
      zoomValue,
      0.4
    );

  }

}

// ================================================================
// END OF COMPLETE APDE SOURCE
// ================================================================
