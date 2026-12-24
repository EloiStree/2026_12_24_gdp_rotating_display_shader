Ajouter a un project Godot vide:  
``` cmd
git clone https://github.com/EloiStree/2026_12_24_gdp_rotating_display_shader.git addons/2026_12_24_gdp_rotating_display_shader
```

Ajouter a un git existant:    
``` cmd
git submodule add https://github.com/EloiStree/2026_12_24_gdp_rotating_display_shader addons/2026_12_24_gdp_rotating_display_shader
```

# 2026_12_24_gdp_rotating_display_shader

> Some Godot code to train on rotating LED strip displays.

I am trying to make a game to learn coding.

A rotating display could be a fun exercise.
But it is expensive, breaks easily, and makes noise...

So I think we can use shaders to simulate one.

The challenge is that Android phones and low-end computers run at 20–30 FPS, while the Quest 3 runs at around 55–60 FPS.

When persistence is needed, we require 20–30 RPS.

Two solutions come to mind.

**First:**
- Use a SubViewport with a shader that stores the last N textures.
  - Draft version is done. 

**Second:**
- Send an array of 100 colors per 2-degree interval in a UDP message and draw a texture with a lerp transition between colors.
  - Need to be done one day. ( I know how to do it in Unity but not in Godot) 
