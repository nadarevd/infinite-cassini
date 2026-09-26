# Meadow v5

Reuses v3 footage/music and v4 hero frames. Both 20-second 60fps formats are preserved as separate v5 outputs.

Changes: the phone rises and scales into the radar, which continues at 14% opacity through the app footage and disappears at the end. Headline lines use staggered 250ms clipped slide reveals and 200ms upward exits. Landscape headline block is vertically centered. Clearer feature copy names planting at a park, collecting into the garden, and local listening activity.

End card: white wordmark and a white-tinted transparent capsule. The capsule samples the moving background with displacement along its edge normals, plus directional specular highlights; no background blur is used.

Run `python3 render.py` and `python3 render.py --vertical`, then `python3 verify.py` with the Pillow/NumPy runtime used by v3/v4. `--preview` renders contact sheets without video encoding.
