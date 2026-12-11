# Shader preview harness
Runs the game's Flutter fragment shaders unmodified in WebGL2 (the loader swaps the Flutter header
for a GLSL ES 3.0 one) so the look can be tuned and screenshotted without a device.

    ln -s ../../shaders shaders && python3 -m http.server 4321
    python3 shot.py "http://localhost:4321/index.html?scene=board" out.jpg 400 860 2

Scenes: board (default, `v=` level string), closeup, tilt (`a=` radians), icon, feature (`title=1`).
