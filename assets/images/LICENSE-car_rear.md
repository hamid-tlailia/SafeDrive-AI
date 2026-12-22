# car_rear.png

The car on the dashboard road, seen from behind (driving forward along the
road). Generated for SafeDrive AI with a text-to-image model (not a photo of
a real car or brand), then cut out from its background. The generated
lettering on the number plate was replaced by a blank plate.

- Image model: SG161222/Realistic_Vision_V5.1_noVAE, licence CreativeML
  OpenRAIL-M. The licence lets the outputs be used commercially; its
  use-based restrictions apply to the model, not to this image's normal use.
- Speed-up adapter: latent-consistency/lcm-lora-sdv1-5 (openrail++).
- Decoder: stabilityai/sd-vae-ft-mse (MIT).
- Background removal: facebook/detr-resnet-50-panoptic (Apache-2.0), used
  only as a tool to make the mask.

Prompt: "RAW photo, rear view of a silver sedan, seen from directly behind,
centered, symmetrical, red tail lights, plain black studio background, whole
car visible, high detail, sharp". Seed 11, 6 LCM steps. Generated 2026-12-22.
Replaces the earlier side-view picture (car_side.png), which faced sideways.
