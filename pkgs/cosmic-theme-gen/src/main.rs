use cosmic_config::CosmicConfigEntry;
use cosmic_theme::palette::{Srgb, Srgba};
use cosmic_theme::{Theme, ThemeBuilder, ThemeMode};

fn rgb(hex: &str) -> Srgb {
    let v = u32::from_str_radix(hex.trim_start_matches('#'), 16).expect("hex color");
    let c = |shift: u32| ((v >> shift) & 0xff) as f32 / 255.0;
    Srgb::new(c(16), c(8), c(0))
}

fn main() {
    let [bg, fg, accent, success, warning, destructive]: [String; 6] = std::env::args()
        .skip(1)
        .collect::<Vec<_>>()
        .try_into()
        .expect("usage: cosmic-theme-gen BG FG ACCENT SUCCESS WARNING DESTRUCTIVE");

    let bg = rgb(&bg);
    let builder = ThemeBuilder::dark()
        .bg_color(Srgba::new(bg.red, bg.green, bg.blue, 1.0))
        .neutral_tint(bg)
        .text_tint(rgb(&fg))
        .accent(rgb(&accent))
        .success(rgb(&success))
        .warning(rgb(&warning))
        .destructive(rgb(&destructive));

    let theme = builder.clone().build();
    builder
        .write_entry(&ThemeBuilder::dark_config().unwrap())
        .unwrap();
    theme.write_entry(&Theme::dark_config().unwrap()).unwrap();
    ThemeMode {
        is_dark: true,
        auto_switch: false,
    }
    .write_entry(&ThemeMode::config().unwrap())
    .unwrap();
}
