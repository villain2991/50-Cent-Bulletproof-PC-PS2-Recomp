# Bulletproof PC: small changes to the recompiler's window code. Run by build.ps1 with the engine folder as the argument.
# Every change must match exactly once; if the engine's text is not what this expects, nothing is written and the build stops.
import sys, os

root = sys.argv[1]
MARK5 = 'BPC-PATCH-0.5'
MARK6 = 'BPC-PATCH-0.6'
MARK7 = 'BPC-PATCH-0.7'
MARK8 = 'BPC-PATCH-0.8'
MARK9 = 'BPC-PATCH-0.9'
MARK92 = 'BPC-PATCH-0.9.2'

def load(name):
    with open(os.path.join(root, 'host', name), newline='') as f:
        return f.read()

def save(name, text):
    with open(os.path.join(root, 'host', name), 'w', newline='') as f:
        f.write(text)

def sub(text, old, new, label):
    if text.count(old) != 1:
        raise SystemExit('patch: "%s" found %d times, expected 1' % (label, text.count(old)))
    return text.replace(old, new)

win, qm, qh, km, kh = load('window.cpp'), load('quickmenu.cpp'), load('quickmenu.hpp'), load('keymap.cpp'), load('keymap.hpp')
if MARK92 in win:
    print('already patched')
    sys.exit(0)

if MARK5 not in win:
    # --- keymap: a helper that writes any "name = value" line; neutral key card text (no God of War wording) ---
    kh = sub(kh, 'std::string with_scale(const std::string &file_text, int scale);',
             'std::string with_scale(const std::string &file_text, int scale);\nstd::string with_value(const std::string &file_text, const std::string &name, const std::string &value);', 'kh')
    km = sub(km, 'std::string with_scale(const std::string &file_text, int scale) {',
             'std::string with_value(const std::string &file_text, const std::string &name, const std::string &value) { return with_line(file_text, squash(name), name + " = " + value); }\n\nstd::string with_scale(const std::string &file_text, int scale) {', 'km1')
    for old, new in [('"Roll (evade)"', '"Roll (extra keys)"'), ('"Cross (jump, confirm)"', '"Cross"'), ('"Square (light attack)"', '"Square"'),
                     ('"Triangle (heavy attack, back)"', '"Triangle"'), ('"Circle (grab)"', '"Circle"'), ('"L1 (block)"', '"L1"'),
                     ('"R1 (use, open, climb)"', '"R1"'), ('"L2 (magic)"', '"L2"'), ('"R2 (sub-weapon)"', '"R2"'),
                     ('"Rage (L3 and R3 together)"', '"L3 + R3 together"'), ('"Start (pause, press start)"', '"Start"')]:
        km = sub(km, old, new, old)

    # --- quick menu: four mouse entries ---
    qh = sub(qh, 'change_keys,   //', 'mouse_speed, mouse_dead, invert_x, invert_y,   // Bulletproof PC: live mouse settings\n    change_keys,   //', 'qh enum')
    qh = sub(qh, '    bool fullscreen = false;\n', '    bool fullscreen = false;\n    double mouse_speed = 1.0;   // Bulletproof PC\n    int mouse_dead = 0;         // percent\n    bool invert_x = false, invert_y = false;\n', 'qh values')
    qm = sub(qm, 'constexpr int kEntries = 11;', 'constexpr int kEntries = 15;', 'kEntries')
    qm = sub(qm, 'Command::overscan,   Command::fullscreen,', 'Command::overscan,   Command::mouse_speed, Command::mouse_dead, Command::invert_x, Command::invert_y, Command::fullscreen,', 'kCommands')
    qm = sub(qm, '"F1", "F5", "F8", "F2", "", "", "", "F11", "", "", ""}', '"F1", "F5", "F8", "F2", "", "", "", "", "", "", "", "F11", "", "", ""}', 'kKeys')
    qm = sub(qm, '    case Command::fullscreen: return std::string("Full screen: ")',
     '''    case Command::mouse_speed: { char b[16]; std::snprintf(b, sizeof b, "%.2f", v.mouse_speed); return std::string("Mouse speed:  < ") + b + " >"; }
        case Command::mouse_dead: return "Mouse dead zone:  < " + std::to_string(v.mouse_dead) + "% >";
        case Command::invert_x: return std::string("Invert mouse left/right: ") + (v.invert_x ? "on" : "off");
        case Command::invert_y: return std::string("Invert mouse up/down: ") + (v.invert_y ? "on" : "off");
        case Command::fullscreen: return std::string("Full screen: ")''', 'entry_text')
    qm = sub(qm, 'c == Command::overscan || c == Command::fullscreen ? c', 'c == Command::overscan || c == Command::mouse_speed || c == Command::mouse_dead || c == Command::invert_x || c == Command::invert_y || c == Command::fullscreen ? c', 'side')
    if '#include <cstdio>' not in qm:
        qm = qm.replace('#include <cstring>', '#include <cstdio>\n#include <cstring>', 1)

    # --- window: menu values and commands, sharper mouse, cursor fix ---
    win = sub(win, '        v.fullscreen = SDL_GetWindowFlags(g_window) & SDL_WINDOW_FULLSCREEN;\n',
     '''        v.fullscreen = SDL_GetWindowFlags(g_window) & SDL_WINDOW_FULLSCREEN;
            v.mouse_speed = g_keys.mouse_speed;
            v.mouse_dead = static_cast<int>(g_keys.mouse_deadzone * 100.0 + 0.5);
            v.invert_x = g_keys.mouse_invert & 1;
            v.invert_y = g_keys.mouse_invert & 2;
    ''', 'values')
    win = sub(win, '    case Command::fullscreen: toggle_fullscreen(); break;\n',
     '''    case Command::mouse_speed: {  // BPC-PATCH-0.5
            g_keys.mouse_speed = std::clamp(std::round((g_keys.mouse_speed + 0.25 * step) * 4.0) / 4.0, 0.25, 10.0);
            const std::string value = std::to_string(g_keys.mouse_speed);
            rewrite_keys_file([&](const std::string &t) { return keymap::with_value(t, "mouse_speed", value); }, "mouse speed");
            break;
        }
        case Command::mouse_dead: {
            g_keys.mouse_deadzone = std::clamp(std::round((g_keys.mouse_deadzone * 100.0 + 5 * step) / 5.0) * 5.0, 0.0, 90.0) / 100.0;
            const std::string value = std::to_string(static_cast<int>(g_keys.mouse_deadzone * 100.0 + 0.5));
            rewrite_keys_file([&](const std::string &t) { return keymap::with_value(t, "mouse_deadzone", value); }, "mouse dead zone");
            break;
        }
        case Command::invert_x:
        case Command::invert_y: {
            g_keys.mouse_invert ^= c == Command::invert_x ? 1 : 2;
            const char *word = g_keys.mouse_invert == 3 ? "both" : g_keys.mouse_invert == 1 ? "x" : g_keys.mouse_invert == 2 ? "y" : "off";
            rewrite_keys_file([&](const std::string &t) { return keymap::with_value(t, "mouse_invert", word); }, "mouse invert");
            break;
        }
        case Command::fullscreen: toggle_fullscreen(); break;
    ''', 'commands')
    win = sub(win, 'g_mouse_vx = g_mouse_vx * 0.5 + 0.5 * g_mouse_sum_x / dt;\n        g_mouse_vy = g_mouse_vy * 0.5 + 0.5 * g_mouse_sum_y / dt;',
              'g_mouse_vx = g_mouse_vx * 0.2 + 0.8 * g_mouse_sum_x / dt;\n        g_mouse_vy = g_mouse_vy * 0.2 + 0.8 * g_mouse_sum_y / dt;', 'smoothing')
    win = sub(win, 'double d = v * 60.0 * g_keys.mouse_speed;', 'double d = v * 90.0 * g_keys.mouse_speed;', 'gain')
    win = sub(win, '                reload_keys_if_changed();\n            }\n            apply_mouse_mode();\n',
     '''                reload_keys_if_changed();
                }
                apply_mouse_mode();
                // the pointer must not show over the game after switching back (it stayed as a small square at the centre)
                if (!g_menu.is_open() && g_card.state.load() != 1) SDL_ShowCursor(SDL_DISABLE);
    ''', 'cursor')

if MARK6 not in win:
    # ===================== 0.6: the mouse turns the camera itself =====================
    kh = sub(kh, '    int mouse_invert = 0;      // 0 none, 1 left-right, 2 up-down, 3 both\n',
             '    int mouse_invert = 0;      // 0 none, 1 left-right, 2 up-down, 3 both\n    int mouse_camera = 1;      // Bulletproof PC: 1 the mouse turns the game camera itself, 0 it only pushes a stick\n', 'kh camera')
    km = sub(km, '        if (name == "mousespeed") {\n',
             r'''        if (name == "mousecamera") {  // BPC-PATCH-0.6
                const std::string v = squash(value);
                if (v == "on" || v == "yes" || v == "true" || v == "1") config.mouse_camera = 1;
                else if (v == "off" || v == "no" || v == "false" || v == "0") config.mouse_camera = 0;
                else bad("mouse_camera is on or off, ignored");
                continue;
            }
            if (name == "mousespeed") {
    ''', 'km parse')
    km = sub(km, r'''        "mouse_deadzone = 0\n"
    ''',
             r'''        "mouse_deadzone = 0\n"
            "# mouse_camera: on = the mouse turns and tilts the camera itself (Bulletproof PC); off = it only pushes the stick above\n"
            "mouse_camera = on\n"
    ''', 'km default')
    qh = sub(qh, 'invert_x, invert_y,   //', 'invert_x, invert_y, mouse_cam,   //', 'qh enum6')
    qh = sub(qh, '    bool invert_x = false, invert_y = false;\n', '    bool invert_x = false, invert_y = false;\n    bool mouse_cam = true;      // Bulletproof PC: direct mouse camera\n', 'qh values6')
    qm = sub(qm, 'constexpr int kEntries = 15;', 'constexpr int kEntries = 16;', 'kEntries6')
    qm = sub(qm, 'Command::invert_x, Command::invert_y, Command::fullscreen,', 'Command::invert_x, Command::invert_y, Command::mouse_cam, Command::fullscreen,', 'kCommands6')
    qm = sub(qm, '"F1", "F5", "F8", "F2", "", "", "", "", "", "", "", "F11", "", "", ""}', '"F1", "F5", "F8", "F2", "", "", "", "", "", "", "", "", "F11", "", "", ""}', 'kKeys6')
    qm = sub(qm, '    case Command::fullscreen: return std::string("Full screen: ")',
             '    case Command::mouse_cam: return std::string("Mouse camera (direct): ") + (v.mouse_cam ? "on" : "off");\n    case Command::fullscreen: return std::string("Full screen: ")', 'entry6')
    qm = sub(qm, 'c == Command::invert_y || c == Command::fullscreen ? c', 'c == Command::invert_y || c == Command::mouse_cam || c == Command::fullscreen ? c', 'side6')

    win = sub(win, '#include "ps2/system.hpp"\n', '#include "ps2/system.hpp"\n#include "ps2/memory.hpp"\n', 'include memory')
    win = sub(win, 'double g_mouse_vx = 0.0, g_mouse_vy = 0.0;  // counts per millisecond, smoothed\n',
              'double g_mouse_vx = 0.0, g_mouse_vy = 0.0;  // counts per millisecond, smoothed\nint g_cam_dx = 0, g_cam_dy = 0;  // BPC-PATCH-0.6: mouse counts waiting for the direct camera\n', 'globals6')
    win = sub(win, 'g_keys.mouse_stick != 0 && !g_menu.is_open()', '(g_keys.mouse_stick != 0 || g_keys.mouse_camera != 0) && !g_menu.is_open()', 'mode6')
    win = sub(win, '    g_mouse_vx = g_mouse_vy = 0.0;\n}\n', '    g_mouse_vx = g_mouse_vy = 0.0;\n    g_cam_dx = g_cam_dy = 0;\n}\n', 'mode6b')
    win = sub(win, '        if (e.type == SDL_MOUSEMOTION && g_keys.mouse_stick) {\n            g_mouse_sum_x += e.motion.xrel;',
              '''        if (e.type == SDL_MOUSEMOTION && g_keys.mouse_camera && SDL_GetRelativeMouseMode() == SDL_TRUE) {
                g_cam_dx += e.motion.xrel;
                g_cam_dy += e.motion.yrel;
            }
            if (e.type == SDL_MOUSEMOTION && g_keys.mouse_stick) {
                g_mouse_sum_x += e.motion.xrel;''', 'motion6')
    win = sub(win, '    if (g_keys.mouse_stick) {\n        std::uint8_t mx = 0x80', '    if (g_keys.mouse_stick && !g_keys.mouse_camera) {\n        std::uint8_t mx = 0x80', 'stick6')
    win = sub(win, 'void poll_port(int port) {\n', r'''// BPC-PATCH-0.6: the mouse turns the camera itself. The game keeps the camera's tilt and turn, in radians, as two floats at 0x0055B520
    // of its memory (found by comparing saved states: tilt -0.873 looking all the way up, +1.047 all the way down, the turn is a full circle).
    // The right stick changes the same two numbers, so adding the mouse to them is what a stick does, only straight from the mouse.
    // The numbers are checked first: where they do not look like angles (another level, a film) nothing is written.
    void apply_mouse_camera() {
        if (!g_keys.mouse_camera) {
            g_cam_dx = g_cam_dy = 0;
            return;
        }
        const int dx = g_cam_dx, dy = g_cam_dy;
        g_cam_dx = g_cam_dy = 0;
        if ((dx == 0 && dy == 0) || g_menu.is_open() || g_card.state.load() != 0) return;
        constexpr std::uint32_t kCameraAddress = 0x0055B520;
        static bool refused = false, reported = false;
        float angle[2];
        std::memcpy(angle, ps2::g_ram + kCameraAddress, sizeof angle);
        if (!(std::isfinite(angle[0]) && std::isfinite(angle[1]) && std::fabs(angle[0]) <= 1.3f && std::fabs(angle[1]) <= 3.3f)) {
            if (!refused) std::fprintf(stderr, "[camera] the numbers at 0x%08X do not look like camera angles (%g, %g): the mouse camera waits\n", kCameraAddress, angle[0], angle[1]);
            refused = true;
            return;
        }
        refused = false;
        if (!reported) {
            reported = true;
            std::fprintf(stderr, "[camera] mouse camera at 0x%08X: tilt %.3f, turn %.3f\n", kCameraAddress, angle[0], angle[1]);
        }
        const double k = 0.0008 * g_keys.mouse_speed;  // radians for one count of the mouse
        double pitch = angle[0] + ((g_keys.mouse_invert & 2) ? -dy : dy) * k;  // the mouse up is a negative count, and looking up is a lower number
        double yaw = angle[1] + ((g_keys.mouse_invert & 1) ? -dx : dx) * k;
        pitch = std::clamp(pitch, -0.87266, 1.0472);
        const double kPi = 3.14159265358979;
        if (yaw > kPi) yaw -= 2 * kPi;
        if (yaw < -kPi) yaw += 2 * kPi;
        angle[0] = static_cast<float>(pitch);
        angle[1] = static_cast<float>(yaw);
        std::memcpy(ps2::g_ram + kCameraAddress, angle, sizeof angle);
    }

    void poll_port(int port) {
    ''', 'function6')
    win = sub(win, '    if (port == 0) read_keyboard(pressed, lx, ly, rx, ry);\n', '    if (port == 0) {\n        read_keyboard(pressed, lx, ly, rx, ry);\n        apply_mouse_camera();\n    }\n', 'call6')
    win = sub(win, '        v.invert_y = g_keys.mouse_invert & 2;\n', '        v.invert_y = g_keys.mouse_invert & 2;\n        v.mouse_cam = g_keys.mouse_camera != 0;\n', 'values6')
    win = sub(win, '    case Command::fullscreen: toggle_fullscreen(); break;\n',
              '''    case Command::mouse_cam: {  // BPC-PATCH-0.6
            g_keys.mouse_camera = g_keys.mouse_camera ? 0 : 1;
            rewrite_keys_file([&](const std::string &t) { return keymap::with_value(t, "mouse_camera", g_keys.mouse_camera ? "on" : "off"); }, "mouse camera");
            break;
        }
        case Command::fullscreen: toggle_fullscreen(); break;
    ''', 'command6')

sub7 = (lambda text, *args: text) if MARK7 in win else sub  # 0.7's changes are made only once
# ===================== 0.7: the game's own button names, weapon wheel =====================
kh = sub7(kh, '    int mouse_camera = 1;      // Bulletproof PC: 1 the mouse turns the game camera itself, 0 it only pushes a stick\n',
         '    int mouse_camera = 1;      // Bulletproof PC: 1 the mouse turns the game camera itself, 0 it only pushes a stick\n'
         '    int weapon_wheel = 1;      // Bulletproof PC: 0 off, 1 the mouse wheel cycles the weapons (holds R2, pushes the left stick), 2 the other way round\n'
         '    int wheel_open = 160, wheel_push = 110, wheel_close = 150;  // milliseconds: before the first step, one step, after the last step\n', 'kh wheel')
km = sub7(km, '        if (name == "mousecamera") {  // BPC-PATCH-0.6\n',
         r"""        if (name == "weaponwheel") {  // BPC-PATCH-0.7
            const std::string v = squash(value);
            if (v == "on" || v == "yes" || v == "true" || v == "1") config.weapon_wheel = 1;
            else if (v == "reverse" || v == "reversed" || v == "2") config.weapon_wheel = 2;
            else if (v == "off" || v == "no" || v == "false" || v == "0") config.weapon_wheel = 0;
            else bad("weapon_wheel is on, reverse or off, ignored");
            continue;
        }
        if (name == "wheelopen" || name == "wheelpush" || name == "wheelclose") {
            char *tail = nullptr;
            const long v = std::strtol(value.c_str(), &tail, 10);
            if (value.empty() || *tail || v < 20 || v > 1000) {
                bad(name + " is a number of milliseconds from 20 to 1000, ignored");
                continue;
            }
            (name == "wheelopen" ? config.wheel_open : name == "wheelpush" ? config.wheel_push : config.wheel_close) = static_cast<int>(v);
            continue;
        }
        if (name == "mousecamera") {  // BPC-PATCH-0.6
""", 'km parse7')
km = sub7(km, r"""        "mouse_camera = on\n"
""", r"""        "mouse_camera = on\n"
        "# weapon_wheel: on = the mouse wheel cycles the weapons: it holds R2 (the weapon inventory, as the manual describes) and pushes the\n"
        "# left stick left or right once for every notch. reverse = the other direction, off = the wheel does nothing special.\n"
        "# wheel_open, wheel_push and wheel_close are milliseconds: the wait before the first step, how long a step pushes the stick, and how\n"
        "# long R2 stays held after the last step (then the weapon is chosen). Raise them if the game skips a step.\n"
        "weapon_wheel = on\n"
        "wheel_open = 160\n"
        "wheel_push = 110\n"
        "wheel_close = 150\n"
""", 'km default7')
old_lines = r"""    line("Cross", list(c, Cross));
    line("Square", list(c, Square));
    line("Triangle", list(c, Triangle));
    line("Circle", list(c, Circle));
    line("L1", list(c, L1));
    line("R1", list(c, R1));
    line("L2", list(c, L2));
    line("R2", list(c, R2));
    line("L3 + R3 together", list(c, Rage));
    line("Start", list(c, Start));
    line("Select", list(c, Select));
    line("D-pad (menus)", list(c, DpadUp) + ", " + list(c, DpadDown) + ", " + list(c, DpadLeft) + ", " + list(c, DpadRight));
    line("L3, R3 (sticks pressed in)", list(c, L3) + ", " + list(c, R3));
"""
new_lines = r"""    // BPC-PATCH-0.7: the game's own names for the buttons (the manual's Controls page)
    line("Fire weapons (R1)", list(c, R1));
    line("Jump (Cross)", list(c, Cross));
    line("Crouch (L1)", list(c, L1));
    line("Hostage, execute, grab mobile cover (Circle)", list(c, Circle));
    line("Action, reload, counter-kill, take cover, swap weapon, steal (Square)", list(c, Square));
    line("Evade, dive, dual-wield, interrogate (Triangle)", list(c, Triangle));
    line("Heal, needs Painkiller Pills (L2)", list(c, L2));
    line("Weapon inventory, hold and cycle with the left stick (R2)", list(c, R2));
    line("Center the camera (L3 + R3 together)", list(c, Rage));
    line("Pause, G-Unit Mobile (Start)", list(c, Start));
    line("Name of the music track (Select)", list(c, Select));
    line("Change music track (D-pad left, right)", list(c, DpadLeft) + ", " + list(c, DpadRight));
    line("Menus (D-pad up, down)", list(c, DpadUp) + ", " + list(c, DpadDown));
    line("Camera and manual aim", c.mouse_camera ? "the mouse (turns the camera itself)" : (c.mouse_stick ? "the mouse (pushes the right stick)" : list(c, RightUp) + ", " + list(c, RightLeft) + ", " + list(c, RightDown) + ", " + list(c, RightRight)));
    line("Weapon wheel", c.weapon_wheel ? "the mouse wheel cycles the weapons" : "off");
    line("L3, R3 (sticks pressed in; the game uses them together only)", list(c, L3) + ", " + list(c, R3));
"""
km = sub7(km, old_lines, new_lines, 'card7')
km = sub7(km, r"""        "D-pad Up", "D-pad Down", "D-pad Left", "D-pad Right", "Left stick Up", "Left stick Down", "Left stick Left", "Left stick Right",
        "Right stick Up", "Right stick Down", "Right stick Left", "Right stick Right", "Cross", "Circle", "Square", "Triangle",
        "L1", "R1", "L2", "R2", "L3", "R3", "Start", "Select", "Roll", "Rage (L3 + R3)"};""",
r"""        "D-pad Up (menus)", "D-pad Down (menus)", "Music track back (D-pad Left)", "Music track next (D-pad Right)", "Walk up", "Walk down", "Walk left", "Walk right",
        "Camera up (stick)", "Camera down (stick)", "Camera left (stick)", "Camera right (stick)", "Jump (Cross)", "Hostage / Execute (Circle)",
        "Action / Reload (Square)", "Evade / Dive (Triangle)", "Crouch (L1)", "Fire (R1)", "Heal (L2)", "Weapon inventory (R2)", "L3", "R3",
        "Pause (Start)", "Music title (Select)", "Roll (extra keys)", "Center camera (L3 + R3)"};""", 'labels7')

win = sub7(win, '// the keyboard and the mouse as the first controller\nvoid read_keyboard(',
r"""// BPC-PATCH-0.7: the mouse wheel cycles the weapons. The manual: the weapon inventory opens while R2 is held, the left stick cycles
// through the weapons, and letting go of R2 equips the one chosen. A notch of the wheel is a push of the left stick (left or right) while
// R2 is held; several notches queue their pushes one after the other, and R2 is let go a moment after the last one.
struct WheelPush {
    Uint32 from, to;
    int dir;
};
std::vector<WheelPush> g_wheel_pushes;
Uint32 g_wheel_end = 0, g_wheel_last = 0;
bool g_wheel_on = false;

void weapon_wheel_tick(int dir) {
    const Uint32 now = SDL_GetTicks();
    Uint32 from;
    if (!g_wheel_on || static_cast<Sint32>(g_wheel_end - now) <= 0) {
        g_wheel_on = true;
        g_wheel_pushes.clear();
        from = now + static_cast<Uint32>(g_keys.wheel_open);
    } else {
        from = g_wheel_last + 70;  // a short pause with the stick back in the middle, so the game sees every step
        if (static_cast<Sint32>(from - now) < 0) from = now;
    }
    const Uint32 to = from + static_cast<Uint32>(g_keys.wheel_push);
    g_wheel_pushes.push_back({from, to, dir});
    g_wheel_last = to;
    g_wheel_end = to + static_cast<Uint32>(g_keys.wheel_close);
}

// the keyboard and the mouse as the first controller
void read_keyboard(""", 'wheel fn7')
win = sub7(win, '    if (g_keys.mouse_stick && !g_keys.mouse_camera) {\n        std::uint8_t mx = 0x80',
r"""    if (g_wheel_on) {  // BPC-PATCH-0.7
        if (static_cast<Sint32>(g_wheel_end - now) <= 0) {
            g_wheel_on = false;
            g_wheel_pushes.clear();
        } else {
            pressed |= kR2;
            for (const WheelPush &p : g_wheel_pushes)
                if (static_cast<Sint32>(now - p.from) >= 0 && static_cast<Sint32>(p.to - now) > 0) lx = p.dir < 0 ? 0x00 : 0xFF;
        }
    }
    if (g_keys.mouse_stick && !g_keys.mouse_camera) {
        std::uint8_t mx = 0x80""", 'wheel call7')
win = sub7(win, '        if (e.type == SDL_MOUSEWHEEL) {\n',
r"""        if (e.type == SDL_MOUSEWHEEL && g_keys.weapon_wheel && e.wheel.y != 0 && !g_menu.is_open() && g_card.state.load() == 0 &&
            (SDL_GetWindowFlags(g_window) & SDL_WINDOW_INPUT_FOCUS))
            weapon_wheel_tick(((e.wheel.y > 0) != (g_keys.weapon_wheel == 2)) ? -1 : 1);
        if (e.type == SDL_MOUSEWHEEL) {
""", 'wheel event7')

sub8 = (lambda text, *args: text) if MARK8 in win else sub  # 0.8's changes are made only once
# ===================== 0.8: the weapon wheel is slower and stays open =====================
kh = sub8(kh, '    int wheel_open = 160, wheel_push = 110, wheel_close = 150;  // milliseconds: before the first step, one step, after the last step\n',
         '    int wheel_open = 320, wheel_push = 120, wheel_gap = 150, wheel_close = 700;  // BPC-PATCH-0.8 milliseconds: before the first step, one step, between steps, after the last step\n', 'kh wheel8')
km = sub8(km, '        if (name == "wheelopen" || name == "wheelpush" || name == "wheelclose") {\n',
         '        if (name == "wheelopen" || name == "wheelpush" || name == "wheelgap" || name == "wheelclose") {\n', 'km parse8a')
km = sub8(km, '            (name == "wheelopen" ? config.wheel_open : name == "wheelpush" ? config.wheel_push : config.wheel_close) = static_cast<int>(v);\n',
         '            (name == "wheelopen" ? config.wheel_open : name == "wheelpush" ? config.wheel_push : name == "wheelgap" ? config.wheel_gap : config.wheel_close) = static_cast<int>(v);\n', 'km parse8b')
km = sub8(km, '        "# wheel_open, wheel_push and wheel_close are milliseconds: the wait before the first step, how long a step pushes the stick, and how\\n"\n',
         '        "# wheel_open, wheel_push, wheel_gap and wheel_close are milliseconds: the wait before the first step (the inventory must be open),\\n"\n'
         '        "# how long a step pushes the stick, the pause between two steps, and how long R2 stays held after the last step (a new notch of\\n"\n', 'km default8a')
km = sub8(km, '        "# long R2 stays held after the last step (then the weapon is chosen). Raise them if the game skips a step.\\n"\n',
         '        "# the wheel keeps the inventory open; then the weapon is chosen). Raise wheel_open if a single notch closes it without a step,\\n"\n'
         '        "# wheel_gap if a long spin goes too fast, wheel_close if it closes too soon.\\n"\n', 'km default8b')
km = sub8(km, '        "wheel_open = 160\\n"\n        "wheel_push = 110\\n"\n        "wheel_close = 150\\n"\n',
         '        "wheel_open = 320\\n"\n        "wheel_push = 120\\n"\n        "wheel_gap = 150\\n"\n        "wheel_close = 700\\n"\n', 'km default8c')
win = sub8(win, '    const Uint32 now = SDL_GetTicks();\n    Uint32 from;\n',
          '    const Uint32 now = SDL_GetTicks();\n    int pending = 0;  // BPC-PATCH-0.8\n    if (g_wheel_on)\n        for (const WheelPush &p : g_wheel_pushes)\n            if (static_cast<Sint32>(p.to - now) > 0) ++pending;\n    if (pending >= 3) return;  // a fast spin must not run far ahead of what the game has shown\n    Uint32 from;\n', 'wheel limit8')
win = sub8(win, '        from = g_wheel_last + 70;  // a short pause with the stick back in the middle, so the game sees every step\n',
          '        from = g_wheel_last + static_cast<Uint32>(g_keys.wheel_gap);  // a pause with the stick back in the middle, so the game sees every step\n', 'wheel gap8')

sub9 = (lambda text, *args: text) if MARK9 in win else sub  # 0.9's changes are made only once
# ===================== 0.9: PC wording for the save messages, the pointer is free in a window =====================
kh = sub9(kh, '    int weapon_wheel = 1;',
         '    int pc_text = 1;           // BPC-PATCH-0.9: 1 the memory card messages say what they mean on a PC (save data), 0 as on the console\n    int weapon_wheel = 1;', 'kh text9')
km = sub9(km, '        if (name == "weaponwheel") {  // BPC-PATCH-0.7\n',
         r"""        if (name == "pctext") {  // BPC-PATCH-0.9
            const std::string v = squash(value);
            if (v == "on" || v == "yes" || v == "true" || v == "1") config.pc_text = 1;
            else if (v == "off" || v == "no" || v == "false" || v == "0") config.pc_text = 0;
            else bad("pc_text is on or off, ignored");
            continue;
        }
        if (name == "weaponwheel") {  // BPC-PATCH-0.7
""", 'km parse9')
km = sub9(km, '        "weapon_wheel = on\\n"\n',
         '        "# pc_text: on = the memory card messages (checking, saving, formatting) talk about save data and the PC; off = as on the console\\n"\n'
         '        "pc_text = on\\n"\n        "weapon_wheel = on\\n"\n', 'km default9')

win = sub9(win, '// --- the key file and the key card ---\n',
r"""// --- the key file and the key card ---

// BPC-PATCH-0.9: the game's memory card messages (checking, saving, formatting) say "memory card (8MB)(for PlayStation 2)" and "do not remove
// the controller or switch off the console". They are in the text table the game loads into its memory (Strings\English.str), so they are
// shortened in place there: the same text, but about save data and the PC. Only shorter text fits in the place of the old one. A background
// thread looks for the old words every couple of seconds (also after a quick load, which brings the old table back).
struct TextRule {
    std::string find, repl;
};

const std::vector<TextRule> &text_rules() {
    static const std::vector<TextRule> rules = [] {
        const std::string sp(1, '\xa3'), reg(1, '\xae');  // the game's font: the character after "memory" is a non-breaking space, and (R) is 0xAE
        const std::string card = "(8MB)(for" + sp + "PlayStation" + reg + "2)";
        std::vector<TextRule> r;
        r.push_back({"remove memory" + sp + "card" + sp + card + ", controller, or reset/switch off console.", "close the game or turn off the PC."});
        r.push_back({"memory" + sp + "card" + sp + card, "save" + sp + "data"});
        r.push_back({"Memory" + sp + "card" + sp + card, "Save" + sp + "data"});
        r.push_back({"MEMORY" + sp + "CARD" + sp + "slot", "PC" + sp + "SAVE" + sp + "slot"});
        r.push_back({"MEMORY CARD slot", "PC SAVE slot"});
        return r;
    }();
    return rules;
}

// returns how many places were changed
int patch_game_texts() {
    constexpr std::size_t kFrom = 0x00400000, kTo = 0x01F00000;
    std::uint8_t *const first = ps2::g_ram + kFrom;
    std::uint8_t *const last = ps2::g_ram + std::min<std::size_t>(kTo, ps2::kRamSize);
    int changed = 0;
    for (const TextRule &rule : text_rules()) {
        std::uint8_t *at = first;
        const auto *needle = reinterpret_cast<const std::uint8_t *>(rule.find.data());
        const std::boyer_moore_horspool_searcher<const std::uint8_t *> search(needle, needle + rule.find.size());
        while (at < last) {
            std::uint8_t *p = std::search(at, last, search);
            if (p == last) break;
            std::uint8_t *tail = p + rule.find.size(), *end = tail;
            while (end < last && *end) ++end;  // the entry ends at its NUL
            std::memmove(p + rule.repl.size(), tail, static_cast<std::size_t>(end - tail));
            std::memcpy(p, rule.repl.data(), rule.repl.size());
            std::uint8_t *new_end = p + rule.repl.size() + (end - tail);
            std::memset(new_end, 0, static_cast<std::size_t>(end - new_end));
            at = p + rule.repl.size();
            ++changed;
        }
    }
    return changed;
}

void start_text_patcher() {
    std::thread([] {
        bool reported = false;
        for (;;) {
            std::this_thread::sleep_for(std::chrono::milliseconds(2000));
            if (!g_keys.pc_text) continue;
            const int n = patch_game_texts();
            if (n > 0 && !reported) {
                reported = true;
                std::fprintf(stderr, "[text] %d memory card messages now talk about save data and the PC\n", n);
            }
        }
    }).detach();
}

void sync_pointer();

""", 'text fn9')
win = sub9(win, 'KeyCard &g_card = *new KeyCard;\n',
r"""KeyCard &g_card = *new KeyCard;

// BPC-PATCH-0.9: in a window the pointer is free (it can leave the window, reach the title bar and the other screens); only in full screen
// the game keeps it and hides it.
void sync_pointer() {
    if (!g_window || g_menu.is_open() || g_card.state.load() == 1) return;
    SDL_ShowCursor((SDL_GetWindowFlags(g_window) & SDL_WINDOW_FULLSCREEN) ? SDL_DISABLE : SDL_ENABLE);
}
""", 'sync9')
win = sub9(win, '(g_keys.mouse_stick != 0 || g_keys.mouse_camera != 0) && !g_menu.is_open() && (SDL_GetWindowFlags(g_window) & SDL_WINDOW_INPUT_FOCUS)',
          '(g_keys.mouse_stick != 0 || g_keys.mouse_camera != 0) && !g_menu.is_open() && (SDL_GetWindowFlags(g_window) & SDL_WINDOW_INPUT_FOCUS) &&\n                      (SDL_GetWindowFlags(g_window) & SDL_WINDOW_FULLSCREEN)', 'mode9')
win = sub9(win, '    g_cam_dx = g_cam_dy = 0;\n}\n', '    g_cam_dx = g_cam_dy = 0;\n    sync_pointer();\n}\n', 'mode9b')
win = sub9(win, 'g_keys.mouse_camera && SDL_GetRelativeMouseMode() == SDL_TRUE) {',
          'g_keys.mouse_camera &&\n            (SDL_GetRelativeMouseMode() == SDL_TRUE || (!g_menu.is_open() && g_card.state.load() != 1 && (SDL_GetWindowFlags(g_window) & SDL_WINDOW_INPUT_FOCUS)))) {', 'motion9')
win = sub9(win, 'if (!g_menu.is_open() && g_card.state.load() != 1) SDL_ShowCursor(SDL_DISABLE);\n', 'sync_pointer();\n', 'focus9')
win = sub9(win, '    SDL_SetWindowFullscreen(g_window, full ? 0 : SDL_WINDOW_FULLSCREEN_DESKTOP);\n', '    SDL_SetWindowFullscreen(g_window, full ? 0 : SDL_WINDOW_FULLSCREEN_DESKTOP);\n    apply_mouse_mode();  // BPC-PATCH-0.9: the pointer is held in full screen only\n', 'full9')
win = sub9(win, '    SDL_ShowCursor(SDL_DISABLE);  // no pointer over the game (the title bar and the window\'s edge still show it)\n',
          '    SDL_ShowCursor(SDL_DISABLE);  // no pointer over the game in full screen (a window shows it again, see sync_pointer)\n    start_text_patcher();\n', 'start9')

# ===================== 0.9.2: the pointer option, the weapon wheel with walk keys held =====================
kh = sub(kh, '    int pc_text = 1;',
         '    int cursor = 0;            // BPC-PATCH-0.9.2: the mouse pointer: 0 auto (free in a window, held in full screen), 1 always free and shown, 2 always held and hidden\n    int pc_text = 1;', 'kh cursor92')
kh = sub(kh, 'wheel_gap = 150, wheel_close = 700;', 'wheel_gap = 150, wheel_close = 450;', 'kh close92')
km = sub(km, '        if (name == "pctext") {  // BPC-PATCH-0.9\n',
         r"""        if (name == "cursor") {  // BPC-PATCH-0.9.2
            const std::string v = squash(value);
            if (v == "auto") config.cursor = 0;
            else if (v == "show" || v == "shown" || v == "visible" || v == "free") config.cursor = 1;
            else if (v == "hide" || v == "hidden" || v == "held") config.cursor = 2;
            else bad("cursor is auto, show or hide, ignored");
            continue;
        }
        if (name == "pctext") {  // BPC-PATCH-0.9
""", 'km parse92')
km = sub(km, '        "pc_text = on\\n"\n',
         '        "pc_text = on\\n"\n'
         '        "# cursor: auto = the mouse pointer is free and shown in a window and held and hidden in full screen; show = always free and shown\\n"\n'
         '        "# (the mouse camera then follows the pointer only inside the window); hide = always held in the window and hidden\\n"\n'
         '        "cursor = auto\\n"\n', 'km default92')
km = sub(km, '"wheel_close = 700\\n"', '"wheel_close = 450\\n"', 'km close92')
win = sub(win, 'void sync_pointer();\n',
r"""void sync_pointer();

// BPC-PATCH-0.9.2: is the mouse pointer held in the window and hidden (the mouse then only moves the camera)? The cursor line of keys.ini decides;
// auto: in full screen only.
bool pointer_held() {
    if (g_keys.cursor == 1) return false;
    if (g_keys.cursor == 2) return true;
    return g_window && (SDL_GetWindowFlags(g_window) & SDL_WINDOW_FULLSCREEN);
}
""", 'held92')
win = sub(win, 'SDL_ShowCursor((SDL_GetWindowFlags(g_window) & SDL_WINDOW_FULLSCREEN) ? SDL_DISABLE : SDL_ENABLE);', 'SDL_ShowCursor(pointer_held() ? SDL_DISABLE : SDL_ENABLE);', 'show92')
win = sub(win, '(SDL_GetWindowFlags(g_window) & SDL_WINDOW_INPUT_FOCUS) &&\n                      (SDL_GetWindowFlags(g_window) & SDL_WINDOW_FULLSCREEN)',
          '(SDL_GetWindowFlags(g_window) & SDL_WINDOW_INPUT_FOCUS) &&\n                      pointer_held()', 'want92')
win = sub(win, '            pressed |= kR2;\n            for (const WheelPush &p : g_wheel_pushes)',
          '            pressed |= kR2;\n            lx = ly = 0x80;  // BPC-PATCH-0.9.2: held walk keys must not push the stick while the inventory is cycled\n            for (const WheelPush &p : g_wheel_pushes)', 'wheel92')
save('window.cpp', win); save('quickmenu.cpp', qm); save('quickmenu.hpp', qh); save('keymap.cpp', km); save('keymap.hpp', kh)
print('patched 0.9.2')
