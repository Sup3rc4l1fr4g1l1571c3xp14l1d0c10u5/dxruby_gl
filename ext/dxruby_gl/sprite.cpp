// sprite.cpp - Sprite and Collision implementation
// Compatible with DXRuby's Sprite class API

#include "sprite.h"
#include "image.h"
#include "render_target.h"
#include "window.h"
#include <cmath>
#include <algorithm>
#include <utility>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

namespace dxruby {

// ============================================================================
// Sprite constructor / destructor
// ============================================================================

Sprite::Sprite()
    : x(0), y(0), z(0)
    , image(nullptr)
    , image_rt(nullptr)
    , target(nullptr)
    , angle(0)
    , scale_x(1.0f), scale_y(1.0f)
    , center_x(-1), center_y(-1)
    , alpha(255)
    , blend(BLEND_DEFAULT)
    , visible(true)
    , vanished(false)
    , collision_enable(true)
    , collision_sync(true)
    , offset_sync(false) {
}

Sprite::~Sprite() {
}

// ============================================================================
// Sprite methods
// ============================================================================

void Sprite::Draw() {
    if (!visible || vanished || !HasImage() || IsImageDisposed()) return;

    RenderTarget* rt = target ? target : Window::Instance().GetRenderTarget();
    if (!rt) return;

    // Determine center (auto = image center)
    float cx = center_x;
    float cy = center_y;
    if (cx < 0) cx = (float)GetImageWidth() / 2.0f;
    if (cy < 0) cy = (float)GetImageHeight() / 2.0f;

    // offset_sync: when true, (x, y) is the position where (center_x, center_y)
    // of the image appears on screen (DXRuby compatible behavior)
    // → actual draw position = (x - center_x, y - center_y)
    float draw_x = x;
    float draw_y = y;
    if (offset_sync) {
        draw_x -= cx;
        draw_y -= cy;
    }

    // RenderTarget source: flush pending pictures, then blit texture.
    // Transform/alpha/blend are not applied to RenderTarget sources
    // (same limitation as Window.draw_scale fallback).
    if (image_rt) {
        if (!image_rt->picture_list.empty()) {
            image_rt->Render(image_rt->fbo);
            image_rt->ClearPictures();
        }
        rt->DrawTexture((int)draw_x, (int)draw_y,
                        image_rt->texture, image_rt->width, image_rt->height, z);
        return;
    }

    if (!image) return;

    // Choose draw path based on transform
    if (angle == 0.0f && scale_x == 1.0f && scale_y == 1.0f) {
        rt->DrawImage((int)draw_x, (int)draw_y, image, z, alpha, blend);
    } else {
        rt->DrawImageEx((int)draw_x, (int)draw_y, image, angle, scale_x, scale_y,
                        cx, cy, alpha, blend, z);
    }
}

void Sprite::Vanish() {
    vanished = true;
}

bool Sprite::IsVanished() const {
    return vanished;
}

// ============================================================================
// Collision shape setters
// ============================================================================

void Sprite::SetCollisionPoint(float px, float py) {
    collision_list.clear();
    collision.type = COLLISION_POINT;
    collision.data[0] = px;
    collision.data[1] = py;
}

void Sprite::SetCollisionCircle(float cx, float cy, float r) {
    collision_list.clear();
    collision.type = COLLISION_CIRCLE;
    collision.data[0] = cx;
    collision.data[1] = cy;
    collision.data[2] = r;
}

void Sprite::SetCollisionRect(float x1, float y1, float x2, float y2) {
    collision_list.clear();
    // DXRuby parity (collision.c make_volume_sub): rect upper bound is
    // exclusive ([x1,y1,x2+1,y2+1]). This turns laser2's [i,0,i,0] into a
    // 1x1 cell that scales to a 1x800 beam instead of collapsing to a point.
    collision.type = COLLISION_RECT;
    collision.data[0] = x1;
    collision.data[1] = y1;
    collision.data[2] = x2 + 1.0f;
    collision.data[3] = y2 + 1.0f;
}

void Sprite::SetCollisionTriangle(float x1, float y1, float x2, float y2, float x3, float y3) {
    collision_list.clear();
    collision.type = COLLISION_TRIANGLE;
    collision.data[0] = x1;
    collision.data[1] = y1;
    collision.data[2] = x2;
    collision.data[3] = y2;
    collision.data[4] = x3;
    collision.data[5] = y3;
}

void Sprite::SetCollisionDefault() {
    collision_list.clear();
    if (HasImage() && !IsImageDisposed()) {
        // DXRuby omitted-collision parity: [0,0,w,h] exclusive.
        // SetCollisionRect adds +1 internally, so pass w-1/h-1 here
        // to end up with [0,0,w,h].
        SetCollisionRect(0, 0, (float)(GetImageWidth() - 1), (float)(GetImageHeight() - 1));
    } else {
        collision.type = COLLISION_NONE;
    }
}

void Sprite::ClearCollision() {
    collision_list.clear();
    collision.type = COLLISION_NONE;
}

bool Sprite::SetCollisionShapes(const int* counts, const float* data, int n) {
    if (n <= 0 || !counts || !data) {
        ClearCollision();
        return true;
    }
    for (int i = 0; i < n; ++i) {
        int c = counts[i];
        if (c != 2 && c != 3 && c != 4 && c != 6) return false;
    }
    std::vector<CollisionShape> list;
    list.reserve((size_t)n);
    const float* d = data;
    for (int i = 0; i < n; ++i) {
        switch (counts[i]) {
        case 2: SetCollisionPoint(d[0], d[1]); break;
        case 3: SetCollisionCircle(d[0], d[1], d[2]); break;
        case 4: SetCollisionRect(d[0], d[1], d[2], d[3]); break;
        default: SetCollisionTriangle(d[0], d[1], d[2], d[3], d[4], d[5]); break;
        }
        list.push_back(collision);
        d += counts[i];
    }
    collision = list[0];
    if (list.size() >= 2) collision_list = std::move(list);  // setters cleared it
    return true;
}

int Sprite::GetImageWidth() const {
    if (image_rt) return image_rt->width;
    if (image) return image->width;
    return 0;
}

int Sprite::GetImageHeight() const {
    if (image_rt) return image_rt->height;
    if (image) return image->height;
    return 0;
}

bool Sprite::IsImageDisposed() const {
    if (image_rt) return image_rt->IsDisposed();
    if (image) return image->IsDisposed();
    return true;
}

bool Sprite::HasImage() const {
    return image != nullptr || image_rt != nullptr;
}

// ============================================================================
// Get transformed collision shape (applies angle/scale if collision_sync)
// ============================================================================

CollisionShape Sprite::GetTransformedCollision() const {
    CollisionShape result = collision;

    // If no collision set, use image bounds (DXRuby: [0,0,w,h] exclusive)
    if (result.type == COLLISION_NONE) {
        if (HasImage() && !IsImageDisposed()) {
            result.type = COLLISION_RECT;
            result.data[0] = 0;
            result.data[1] = 0;
            result.data[2] = (float)GetImageWidth();
            result.data[3] = (float)GetImageHeight();
        } else {
            return result;  // No collision possible
        }
    }

    if (!collision_sync || (angle == 0.0f && scale_x == 1.0f && scale_y == 1.0f)) {
        return result;
    }

    // Apply scale
    if (scale_x != 1.0f || scale_y != 1.0f) {
        float cx = center_x < 0 ? (float)GetImageWidth() / 2.0f : center_x;
        float cy = center_y < 0 ? (float)GetImageHeight() / 2.0f : center_y;

        switch (result.type) {
        case COLLISION_POINT:
            result.data[0] = (result.data[0] - cx) * scale_x + cx;
            result.data[1] = (result.data[1] - cy) * scale_y + cy;
            break;
        case COLLISION_CIRCLE:
            result.data[0] = (result.data[0] - cx) * scale_x + cx;
            result.data[1] = (result.data[1] - cy) * scale_y + cy;
            // For circle: if scale_x != scale_y, it becomes an ellipse
            // We approximate by using the average scale for radius
            result.data[2] = result.data[2] * (scale_x + scale_y) / 2.0f;
            break;
        case COLLISION_RECT:
            for (int i = 0; i < 4; i += 2) {
                result.data[i] = (result.data[i] - cx) * scale_x + cx;
                result.data[i + 1] = (result.data[i + 1] - cy) * scale_y + cy;
            }
            break;
        case COLLISION_TRIANGLE:
            for (int i = 0; i < 6; i += 2) {
                result.data[i] = (result.data[i] - cx) * scale_x + cx;
                result.data[i + 1] = (result.data[i + 1] - cy) * scale_y + cy;
            }
            break;
        default:
            break;
        }
    }

    // Apply rotation
    if (angle != 0.0f) {
        float cx = center_x < 0 ? (float)GetImageWidth() / 2.0f : center_x;
        float cy = center_y < 0 ? (float)GetImageHeight() / 2.0f : center_y;
        float rad = angle * (float)M_PI / 180.0f;
        float cosA = cosf(rad);
        float sinA = sinf(rad);

        auto rotate_point = [&](float px, float py) -> std::pair<float, float> {
            float dx = px - cx;
            float dy = py - cy;
            return { dx * cosA - dy * sinA + cx, dx * sinA + dy * cosA + cy };
        };

        switch (result.type) {
        case COLLISION_POINT: {
            auto [rx, ry] = rotate_point(result.data[0], result.data[1]);
            result.data[0] = rx;
            result.data[1] = ry;
            break;
        }
        case COLLISION_CIRCLE: {
            auto [rx, ry] = rotate_point(result.data[0], result.data[1]);
            result.data[0] = rx;
            result.data[1] = ry;
            // Radius unchanged for rotation
            break;
        }
        case COLLISION_RECT: {
            // Rotated rect becomes a triangle-based check (4 corners)
            // For simplicity, we convert to bounding rect after rotation
            float corners[4][2] = {
                { result.data[0], result.data[1] },
                { result.data[2], result.data[1] },
                { result.data[2], result.data[3] },
                { result.data[0], result.data[3] },
            };
            float min_rx = 1e9f, min_ry = 1e9f, max_rx = -1e9f, max_ry = -1e9f;
            for (int i = 0; i < 4; i++) {
                auto [rx, ry] = rotate_point(corners[i][0], corners[i][1]);
                min_rx = std::min(min_rx, rx);
                min_ry = std::min(min_ry, ry);
                max_rx = std::max(max_rx, rx);
                max_ry = std::max(max_ry, ry);
            }
            result.data[0] = min_rx;
            result.data[1] = min_ry;
            result.data[2] = max_rx;
            result.data[3] = max_ry;
            break;
        }
        case COLLISION_TRIANGLE: {
            for (int i = 0; i < 6; i += 2) {
                auto [rx, ry] = rotate_point(result.data[i], result.data[i + 1]);
                result.data[i] = rx;
                result.data[i + 1] = ry;
            }
            break;
        }
        default:
            break;
        }
    }

    return result;
}

// ============================================================================
// DXRuby-parity collision base/center helpers
// ============================================================================

void Sprite::GetSpriteCenter(float* cx, float* cy) const {
    *cx = center_x < 0 ? (float)GetImageWidth() / 2.0f : center_x;
    *cy = center_y < 0 ? (float)GetImageHeight() / 2.0f : center_y;
}

void Sprite::GetCollisionBase(float* bx, float* by) const {
    float cx, cy;
    GetSpriteCenter(&cx, &cy);
    if (offset_sync) {
        *bx = x - cx;
        *by = y - cy;
    } else {
        *bx = x;
        *by = y;
    }
}

bool Sprite::IsRotatedRect() const {
    CollisionType t = collision.type;
    if (t == COLLISION_NONE) {
        // Default is image rect; rotates iff sync on and angle set
        if (!HasImage() || IsImageDisposed()) return false;
        t = COLLISION_RECT;
    }
    return (t == COLLISION_RECT && collision_sync && angle != 0.0f);
}

void Sprite::GetRectWorldCorners(float out[4][2]) const {
    // DXRuby rotation_box parity: scale then rotate around sprite center,
    // translated by collision base. Stored rect is exclusive upper ([x1,y1,x2+1,y2+1]).
    float bx1, by1, bx2, by2;
    if (collision.type == COLLISION_RECT) {
        bx1 = collision.data[0];
        by1 = collision.data[1];
        bx2 = collision.data[2];
        by2 = collision.data[3];
    } else {
        // Default image rect
        bx1 = 0; by1 = 0;
        bx2 = (float)GetImageWidth();
        by2 = (float)GetImageHeight();
    }
    float cx, cy, base_x, base_y;
    GetSpriteCenter(&cx, &cy);
    GetCollisionBase(&base_x, &base_y);
    float sx = collision_sync ? scale_x : 1.0f;
    float sy = collision_sync ? scale_y : 1.0f;
    float ang = collision_sync ? angle : 0.0f;
    float rad = ang * (float)M_PI / 180.0f;
    float cosA = cosf(rad), sinA = sinf(rad);
    float data1x = sx * cosA, data1y = sy * sinA;
    float data2x = sx * sinA, data2y = sy * cosA;
    float lx[4] = { bx1, bx2, bx2, bx1 };
    float ly[4] = { by1, by1, by2, by2 };
    for (int i = 0; i < 4; i++) {
        out[i][0] = (lx[i] - cx) * data1x - (ly[i] - cy) * data1y + cx + base_x;
        out[i][1] = (lx[i] - cx) * data2x + (ly[i] - cy) * data2y + cy + base_y;
    }
}

bool Sprite::GetCircleWorld(float* cx, float* cy, float* r) const {
    float lx, ly, lr;
    if (collision.type == COLLISION_CIRCLE) {
        lx = collision.data[0];
        ly = collision.data[1];
        lr = collision.data[2];
    } else {
        return false;
    }
    float ccx, ccy, base_x, base_y;
    GetSpriteCenter(&ccx, &ccy);
    GetCollisionBase(&base_x, &base_y);
    if (collision_sync) {
        float rad = angle * (float)M_PI / 180.0f;
        float cosA = cosf(rad), sinA = sinf(rad);
        float data1x = scale_x * cosA, data1y = scale_y * sinA;
        float data2x = scale_x * sinA, data2y = scale_y * cosA;
        *cx = (lx - ccx) * data1x - (ly - ccy) * data1y + ccx + base_x;
        *cy = (lx - ccx) * data2x + (ly - ccy) * data2y + ccy + base_y;
        // DXRuby parity: uniform scale uses scale_x for radius.
        // Non-uniform becomes ellipse (handled by caller fallback); here use average.
        *r = lr * (scale_x + scale_y) / 2.0f;
    } else {
        *cx = base_x + lx;
        *cy = base_y + ly;
        *r = lr;
    }
    return true;
}

bool Sprite::PointInQuad(float px, float py, const float q[4][2]) {
    // Quad is convex; test as two triangles
    if (PointInTriangle(px, py, q[0][0], q[0][1], q[1][0], q[1][1], q[2][0], q[2][1])) return true;
    return PointInTriangle(px, py, q[0][0], q[0][1], q[2][0], q[2][1], q[3][0], q[3][1]);
}

float Sprite::DistPointSegmentSq(float px, float py,
                                 float ax, float ay, float bx, float by) {
    float dx = bx - ax, dy = by - ay;
    float len_sq = dx * dx + dy * dy;
    if (len_sq < 1e-12f) {
        float ex = px - ax, ey = py - ay;
        return ex * ex + ey * ey;
    }
    float t = ((px - ax) * dx + (py - ay) * dy) / len_sq;
    t = std::max(0.0f, std::min(1.0f, t));
    float qx = ax + t * dx, qy = ay + t * dy;
    float ex = px - qx, ey = py - qy;
    return ex * ex + ey * ey;
}

bool Sprite::CircleVsQuad(float cx, float cy, float r, const float q[4][2]) {
    if (PointInQuad(cx, cy, q)) return true;
    float r2 = r * r;
    for (int i = 0; i < 4; i++) {
        int j = (i + 1) % 4;
        if (DistPointSegmentSq(cx, cy, q[i][0], q[i][1], q[j][0], q[j][1]) <= r2) return true;
    }
    return false;
}

bool Sprite::QuadVsQuad(const float a[4][2], const float b[4][2]) {
    // SAT on 4 axes (2 per quad)
    for (int q = 0; q < 2; q++) {
        const float(*qd)[2] = (q == 0) ? a : b;
        for (int e = 0; e < 2; e++) {
            int i2 = (e + 1) % 4;
            float ex = qd[i2][0] - qd[e][0];
            float ey = qd[i2][1] - qd[e][1];
            float nx = -ey, ny = ex;
            float len = sqrtf(nx * nx + ny * ny);
            if (len < 1e-9f) continue;
            nx /= len; ny /= len;
            float mina = 1e30f, maxa = -1e30f, minb = 1e30f, maxb = -1e30f;
            for (int i = 0; i < 4; i++) {
                float pa = a[i][0] * nx + a[i][1] * ny;
                mina = std::min(mina, pa); maxa = std::max(maxa, pa);
                float pb = b[i][0] * nx + b[i][1] * ny;
                minb = std::min(minb, pb); maxb = std::max(maxb, pb);
            }
            // DXRuby check_box_box parity: exclusive (touching == no hit)
            if (!(mina < maxb && minb < maxa)) return false;
        }
    }
    return true;
}

bool Sprite::QuadVsTriangle(const float q[4][2],
                            float x1, float y1, float x2, float y2,
                            float x3, float y3) {
    float tx[3] = { x1, x2, x3 }, ty[3] = { y1, y2, y3 };
    for (int i = 0; i < 3; i++) {
        if (PointInQuad(tx[i], ty[i], q)) return true;
    }
    float qp[4][2];
    for (int i = 0; i < 4; i++) { qp[i][0] = q[i][0]; qp[i][1] = q[i][1]; }
    for (int i = 0; i < 4; i++) {
        if (PointInTriangle(qp[i][0], qp[i][1], x1, y1, x2, y2, x3, y3)) return true;
    }
    // Edge intersections
    for (int i = 0; i < 4; i++) {
        int j = (i + 1) % 4;
        if (LineIntersect(q[i][0], q[i][1], q[j][0], q[j][1], x1, y1, x2, y2)) return true;
        if (LineIntersect(q[i][0], q[i][1], q[j][0], q[j][1], x2, y2, x3, y3)) return true;
        if (LineIntersect(q[i][0], q[i][1], q[j][0], q[j][1], x3, y3, x1, y1)) return true;
    }
    return false;
}

// ============================================================================
// Get AABB bounding box for broad-phase collision
// ============================================================================

void Sprite::GetAABB(float* min_x, float* min_y, float* max_x, float* max_y) const {
    // Rotated rect: AABB of exact world corners (broad phase only)
    if (IsRotatedRect()) {
        float q[4][2];
        GetRectWorldCorners(q);
        float xs[4] = { q[0][0], q[1][0], q[2][0], q[3][0] };
        float ys[4] = { q[0][1], q[1][1], q[2][1], q[3][1] };
        *min_x = *std::min_element(xs, xs + 4);
        *min_y = *std::min_element(ys, ys + 4);
        *max_x = *std::max_element(xs, xs + 4);
        *max_y = *std::max_element(ys, ys + 4);
        return;
    }
    CollisionShape cs = GetTransformedCollision();
    float base_x, base_y;
    GetCollisionBase(&base_x, &base_y);

    switch (cs.type) {
    case COLLISION_POINT:
        *min_x = base_x + cs.data[0];
        *min_y = base_y + cs.data[1];
        *max_x = base_x + cs.data[0];
        *max_y = base_y + cs.data[1];
        break;
    case COLLISION_CIRCLE:
        *min_x = base_x + cs.data[0] - cs.data[2];
        *min_y = base_y + cs.data[1] - cs.data[2];
        *max_x = base_x + cs.data[0] + cs.data[2];
        *max_y = base_y + cs.data[1] + cs.data[2];
        break;
    case COLLISION_RECT:
        *min_x = base_x + std::min(cs.data[0], cs.data[2]);
        *min_y = base_y + std::min(cs.data[1], cs.data[3]);
        *max_x = base_x + std::max(cs.data[0], cs.data[2]);
        *max_y = base_y + std::max(cs.data[1], cs.data[3]);
        break;
    case COLLISION_TRIANGLE: {
        float xs[3] = { cs.data[0], cs.data[2], cs.data[4] };
        float ys[3] = { cs.data[1], cs.data[3], cs.data[5] };
        *min_x = base_x + *std::min_element(xs, xs + 3);
        *min_y = base_y + *std::min_element(ys, ys + 3);
        *max_x = base_x + *std::max_element(xs, xs + 3);
        *max_y = base_y + *std::max_element(ys, ys + 3);
        break;
    }
    default:
        *min_x = base_x;
        *min_y = base_y;
        *max_x = base_x;
        *max_y = base_y;
        break;
    }
}

// ============================================================================
// Collision detection
// ============================================================================

// Multi-shape aware entry point: tries every (self shape, other shape)
// pair, temporarily installing each as the current `collision`, and
// restores the current shapes afterwards. Single-shape sprites take the
// direct path.
bool Sprite::Collide(Sprite* other) {
    if (!other) return false;
    if ((collision_list.empty() && other->collision_list.empty()) || other == this) {
        return CollideCurrentShapes(other);
    }
    const CollisionShape saved_a = collision;
    const CollisionShape saved_b = other->collision;
    const CollisionShape* la = collision_list.empty() ? &saved_a : collision_list.data();
    const size_t na = collision_list.empty() ? 1 : collision_list.size();
    const CollisionShape* lb = other->collision_list.empty() ? &saved_b : other->collision_list.data();
    const size_t nb = other->collision_list.empty() ? 1 : other->collision_list.size();
    bool hit = false;
    for (size_t i = 0; i < na && !hit; ++i) {
        collision = la[i];
        for (size_t j = 0; j < nb && !hit; ++j) {
            other->collision = lb[j];
            hit = CollideCurrentShapes(other);
        }
    }
    collision = saved_a;
    other->collision = saved_b;
    return hit;
}

bool Sprite::CollideCurrentShapes(Sprite* other) {
    if (!other || !collision_enable || !other->collision_enable) return false;
    if (vanished || other->vanished) return false;

    // Transformed shapes are needed to decide whether the broad phase
    // applies (points bypass it: see below).
    CollisionShape ta = GetTransformedCollision();
    CollisionShape tb = other->GetTransformedCollision();

    // Broad phase: AABB check (DXRuby check_box_box parity: exclusive).
    // Skipped when either side is a point: a point AABB is degenerate
    // (min == max), so the exclusive overlap test would wrongly reject
    // coincident points (and points lying on the minimum edge of a rect).
    // Point narrow-phase tests are exact and O(1), so no culling is lost.
    if (ta.type != COLLISION_POINT && tb.type != COLLISION_POINT) {
        float ax1, ay1, ax2, ay2;
        float bx1, by1, bx2, by2;
        GetAABB(&ax1, &ay1, &ax2, &ay2);
        other->GetAABB(&bx1, &by1, &bx2, &by2);

        if (!(ax1 < bx2 && bx1 < ax2 && ay1 < by2 && by1 < ay2)) return false;
    }

    // Narrow phase: strict OBB when a rotated rect is involved
    if (IsRotatedRect() || other->IsRotatedRect()) {
        if (CollideExactOBB(other)) return true;
        // If exact OBB says no hit, fall through to generic check?
        // No: exact is authoritative for rotated-rect pairs. Return false
        // to avoid AABB false positives (thin beam over-hit).
        // However non-rect-vs-rect combos without rotation on the other side
        // are already handled exactly inside CollideExactOBB.
        return false;
    }

    // Narrow phase (non-rotated-rect path is exact for point/circle/triangle)
    // (ta/tb were already computed above for the broad-phase decision.)
    CollisionShape a = ta;
    CollisionShape b = tb;
    float abx, aby, bbx, bby;
    GetCollisionBase(&abx, &aby);
    other->GetCollisionBase(&bbx, &bby);

    return CheckCollision(a, abx, aby, b, bbx, bby);
}

bool Sprite::CollideExactOBB(Sprite* other) {
    // Also treat non-rotated explicit rect as OBB for uniform exact path
    auto is_rect_like = [](Sprite* s) {
        if (s->collision.type == COLLISION_RECT) return true;
        if (s->collision.type == COLLISION_NONE && s->HasImage() && !s->IsImageDisposed()) return true;
        return false;
    };
    bool a_rectlike = is_rect_like(this);
    bool b_rectlike = is_rect_like(other);

    // Rect vs Rect (at least one rotated): OBB vs OBB
    if (a_rectlike && b_rectlike) {
        float qa[4][2], qb[4][2];
        GetRectWorldCorners(qa);
        other->GetRectWorldCorners(qb);
        // If neither is actually rotated, QuadVsQuad still exact (equals RectVsRect exclusive)
        return QuadVsQuad(qa, qb);
    }

    // Rect vs Circle
    Sprite* rect_sp = nullptr;
    Sprite* circ_sp = nullptr;
    if (a_rectlike && other->collision.type == COLLISION_CIRCLE) {
        rect_sp = this; circ_sp = other;
    } else if (b_rectlike && collision.type == COLLISION_CIRCLE) {
        rect_sp = other; circ_sp = this;
    }
    if (rect_sp && circ_sp) {
        float q[4][2];
        rect_sp->GetRectWorldCorners(q);
        float cx, cy, r;
        circ_sp->GetCircleWorld(&cx, &cy, &r);
        // Non-uniform circle becomes ellipse in DXRuby; our radius uses average
        // as approximation (uniform case, like laser2 enemies, is exact).
        return CircleVsQuad(cx, cy, r, q);
    }

    // Rect vs Triangle
    Sprite* tri_sp = nullptr;
    rect_sp = nullptr;
    if (a_rectlike && other->collision.type == COLLISION_TRIANGLE) {
        rect_sp = this; tri_sp = other;
    } else if (b_rectlike && collision.type == COLLISION_TRIANGLE) {
        rect_sp = other; tri_sp = this;
    }
    if (rect_sp && tri_sp) {
        float q[4][2];
        rect_sp->GetRectWorldCorners(q);
        CollisionShape t = tri_sp->GetTransformedCollision();
        float tbx, tby;
        tri_sp->GetCollisionBase(&tbx, &tby);
        return QuadVsTriangle(q,
            tbx + t.data[0], tby + t.data[1],
            tbx + t.data[2], tby + t.data[3],
            tbx + t.data[4], tby + t.data[5]);
    }

    // Rect vs Point
    Sprite* pt_sp = nullptr;
    rect_sp = nullptr;
    if (a_rectlike && other->collision.type == COLLISION_POINT) {
        rect_sp = this; pt_sp = other;
    } else if (b_rectlike && collision.type == COLLISION_POINT) {
        rect_sp = other; pt_sp = this;
    }
    if (rect_sp && pt_sp) {
        float q[4][2];
        rect_sp->GetRectWorldCorners(q);
        CollisionShape p = pt_sp->GetTransformedCollision();
        float pbx, pby;
        pt_sp->GetCollisionBase(&pbx, &pby);
        return PointInQuad(pbx + p.data[0], pby + p.data[1], q);
    }

    // Fallback (should not reach for rotated-rect entry): generic check
    CollisionShape a = GetTransformedCollision();
    CollisionShape b = other->GetTransformedCollision();
    float abx, aby, bbx, bby;
    GetCollisionBase(&abx, &aby);
    other->GetCollisionBase(&bbx, &bby);
    return CheckCollision(a, abx, aby, b, bbx, bby);
}

std::vector<Sprite*> Sprite::Check(Sprite* other) {
    std::vector<Sprite*> result;
    if (!other || !collision_enable || !other->collision_enable) return result;
    if (vanished || other->vanished) return result;

    if (Collide(other)) {
        result.push_back(other);
    }
    return result;
}

// ============================================================================
// Static collision detection helpers
// ============================================================================

bool Sprite::CheckCollision(const CollisionShape& a, float ax, float ay,
                            const CollisionShape& b, float bx, float by) {
    if (a.type == COLLISION_NONE || b.type == COLLISION_NONE) return false;

    // Offset collision shapes by sprite base position.
    // Only position slots are offset; radii (data[2] for circles) stay intact.
    float ad[6], bd[6];
    for (int i = 0; i < 6; i++) {
        ad[i] = a.data[i];
        bd[i] = b.data[i];
    }
    auto offset_shape = [](float* d, CollisionType t, float ox, float oy) {
        switch (t) {
        case COLLISION_POINT:
            d[0] += ox; d[1] += oy;
            break;
        case COLLISION_CIRCLE:
            d[0] += ox; d[1] += oy;
            break;
        case COLLISION_RECT:
            d[0] += ox; d[1] += oy; d[2] += ox; d[3] += oy;
            break;
        case COLLISION_TRIANGLE:
            d[0] += ox; d[1] += oy; d[2] += ox; d[3] += oy; d[4] += ox; d[5] += oy;
            break;
        default:
            break;
        }
    };
    offset_shape(ad, a.type, ax, ay);
    offset_shape(bd, b.type, bx, by);

    // Dispatch based on type combination
    switch (a.type) {
    case COLLISION_POINT:
        switch (b.type) {
        case COLLISION_POINT:    return PointVsPoint(ad[0], ad[1], bd[0], bd[1]);
        case COLLISION_CIRCLE:   return PointVsCircle(ad[0], ad[1], bd[0], bd[1], b.data[2]);
        case COLLISION_RECT:     return PointVsRect(ad[0], ad[1], bd[0], bd[1], bd[2], bd[3]);
        case COLLISION_TRIANGLE: return PointVsTriangle(ad[0], ad[1], bd[0], bd[1], bd[2], bd[3], bd[4], bd[5]);
        default: break;
        }
        break;
    case COLLISION_CIRCLE:
        switch (b.type) {
        case COLLISION_POINT:    return PointVsCircle(bd[0], bd[1], ad[0], ad[1], a.data[2]);
        case COLLISION_CIRCLE:   return CircleVsCircle(ad[0], ad[1], a.data[2], bd[0], bd[1], b.data[2]);
        case COLLISION_RECT:     return CircleVsRect(ad[0], ad[1], a.data[2], bd[0], bd[1], bd[2], bd[3]);
        case COLLISION_TRIANGLE: return CircleVsTriangle(ad[0], ad[1], a.data[2], bd[0], bd[1], bd[2], bd[3], bd[4], bd[5]);
        default: break;
        }
        break;
    case COLLISION_RECT:
        switch (b.type) {
        case COLLISION_POINT:    return PointVsRect(bd[0], bd[1], ad[0], ad[1], ad[2], ad[3]);
        case COLLISION_CIRCLE:   return CircleVsRect(bd[0], bd[1], b.data[2], ad[0], ad[1], ad[2], ad[3]);
        case COLLISION_RECT:     return RectVsRect(ad[0], ad[1], ad[2], ad[3], bd[0], bd[1], bd[2], bd[3]);
        case COLLISION_TRIANGLE: return RectVsTriangle(ad[0], ad[1], ad[2], ad[3], bd[0], bd[1], bd[2], bd[3], bd[4], bd[5]);
        default: break;
        }
        break;
    case COLLISION_TRIANGLE:
        switch (b.type) {
        case COLLISION_POINT:    return PointVsTriangle(bd[0], bd[1], ad[0], ad[1], ad[2], ad[3], ad[4], ad[5]);
        case COLLISION_CIRCLE:   return CircleVsTriangle(bd[0], bd[1], b.data[2], ad[0], ad[1], ad[2], ad[3], ad[4], ad[5]);
        case COLLISION_RECT:     return RectVsTriangle(bd[0], bd[1], bd[2], bd[3], ad[0], ad[1], ad[2], ad[3], ad[4], ad[5]);
        case COLLISION_TRIANGLE: return TriangleVsTriangle(ad[0], ad[1], ad[2], ad[3], ad[4], ad[5], bd[0], bd[1], bd[2], bd[3], bd[4], bd[5]);
        default: break;
        }
        break;
    default:
        break;
    }

    return false;
}

// ============================================================================
// Primitive collision tests
// ============================================================================

bool Sprite::PointVsPoint(float ax, float ay, float bx, float by) {
    // Points collide if they are at the same position (with small epsilon)
    return (fabsf(ax - bx) < 0.5f && fabsf(ay - by) < 0.5f);
}

bool Sprite::PointVsCircle(float px, float py, float cx, float cy, float r) {
    float dx = px - cx;
    float dy = py - cy;
    return (dx * dx + dy * dy) <= (r * r);
}

bool Sprite::PointVsRect(float px, float py, float x1, float y1, float x2, float y2) {
    // DXRuby check_point_box parity: [x1,x2) exclusive upper
    float rx1 = std::min(x1, x2), ry1 = std::min(y1, y2);
    float rx2 = std::max(x1, x2), ry2 = std::max(y1, y2);
    return (px >= rx1 && px < rx2 && py >= ry1 && py < ry2);
}

bool Sprite::PointVsTriangle(float px, float py,
                             float x1, float y1, float x2, float y2, float x3, float y3) {
    return PointInTriangle(px, py, x1, y1, x2, y2, x3, y3);
}

bool Sprite::CircleVsCircle(float cx1, float cy1, float r1, float cx2, float cy2, float r2) {
    float dx = cx1 - cx2;
    float dy = cy1 - cy2;
    float dist_sq = dx * dx + dy * dy;
    float r_sum = r1 + r2;
    return dist_sq <= (r_sum * r_sum);
}

bool Sprite::CircleVsRect(float cx, float cy, float r, float x1, float y1, float x2, float y2) {
    float rx1 = std::min(x1, x2), ry1 = std::min(y1, y2);
    float rx2 = std::max(x1, x2), ry2 = std::max(y1, y2);

    // Find closest point on rect to circle center
    float closest_x = std::max(rx1, std::min(cx, rx2));
    float closest_y = std::max(ry1, std::min(cy, ry2));

    float dx = cx - closest_x;
    float dy = cy - closest_y;
    return (dx * dx + dy * dy) <= (r * r);
}

bool Sprite::CircleVsTriangle(float cx, float cy, float r,
                              float x1, float y1, float x2, float y2, float x3, float y3) {
    // Check if circle center is inside triangle
    if (PointInTriangle(cx, cy, x1, y1, x2, y2, x3, y3)) return true;

    // Check distance from circle center to each edge
    auto point_to_segment_dist_sq = [](float px, float py, float ax, float ay, float bx, float by) -> float {
        float dx = bx - ax, dy = by - ay;
        float len_sq = dx * dx + dy * dy;
        if (len_sq < 1e-6f) {
            float ex = px - ax, ey = py - ay;
            return ex * ex + ey * ey;
        }
        float t = ((px - ax) * dx + (py - ay) * dy) / len_sq;
        t = std::max(0.0f, std::min(1.0f, t));
        float proj_x = ax + t * dx;
        float proj_y = ay + t * dy;
        float ex = px - proj_x, ey = py - proj_y;
        return ex * ex + ey * ey;
    };

    float r_sq = r * r;
    if (point_to_segment_dist_sq(cx, cy, x1, y1, x2, y2) <= r_sq) return true;
    if (point_to_segment_dist_sq(cx, cy, x2, y2, x3, y3) <= r_sq) return true;
    if (point_to_segment_dist_sq(cx, cy, x3, y3, x1, y1) <= r_sq) return true;

    return false;
}

bool Sprite::RectVsRect(float ax1, float ay1, float ax2, float ay2,
                        float bx1, float by1, float bx2, float by2) {
    // DXRuby check_box_box parity: exclusive (touching edges == no hit)
    float rx1 = std::min(ax1, ax2), ry1 = std::min(ay1, ay2);
    float rx2 = std::max(ax1, ax2), ry2 = std::max(ay1, ay2);
    float sx1 = std::min(bx1, bx2), sy1 = std::min(by1, by2);
    float sx2 = std::max(bx1, bx2), sy2 = std::max(by1, by2);

    return (rx1 < sx2 && sx1 < rx2 && ry1 < sy2 && sy1 < ry2);
}

bool Sprite::RectVsTriangle(float rx1, float ry1, float rx2, float ry2,
                            float x1, float y1, float x2, float y2, float x3, float y3) {
    // Normalize rect
    float rnx1 = std::min(rx1, rx2), rny1 = std::min(ry1, ry2);
    float rnx2 = std::max(rx1, rx2), rny2 = std::max(ry1, ry2);

    // Check if any triangle vertex is inside rect
    if (PointVsRect(x1, y1, rnx1, rny1, rnx2, rny2)) return true;
    if (PointVsRect(x2, y2, rnx1, rny1, rnx2, rny2)) return true;
    if (PointVsRect(x3, y3, rnx1, rny1, rnx2, rny2)) return true;

    // Check if any rect corner is inside triangle
    if (PointInTriangle(rnx1, rny1, x1, y1, x2, y2, x3, y3)) return true;
    if (PointInTriangle(rnx2, rny1, x1, y1, x2, y2, x3, y3)) return true;
    if (PointInTriangle(rnx2, rny2, x1, y1, x2, y2, x3, y3)) return true;
    if (PointInTriangle(rnx1, rny2, x1, y1, x2, y2, x3, y3)) return true;

    // Check edge intersections
    if (LineIntersect(rnx1, rny1, rnx2, rny1, x1, y1, x2, y2)) return true;
    if (LineIntersect(rnx1, rny1, rnx2, rny1, x2, y2, x3, y3)) return true;
    if (LineIntersect(rnx1, rny1, rnx2, rny1, x3, y3, x1, y1)) return true;

    if (LineIntersect(rnx2, rny1, rnx2, rny2, x1, y1, x2, y2)) return true;
    if (LineIntersect(rnx2, rny1, rnx2, rny2, x2, y2, x3, y3)) return true;
    if (LineIntersect(rnx2, rny1, rnx2, rny2, x3, y3, x1, y1)) return true;

    if (LineIntersect(rnx2, rny2, rnx1, rny2, x1, y1, x2, y2)) return true;
    if (LineIntersect(rnx2, rny2, rnx1, rny2, x2, y2, x3, y3)) return true;
    if (LineIntersect(rnx2, rny2, rnx1, rny2, x3, y3, x1, y1)) return true;

    if (LineIntersect(rnx1, rny2, rnx1, rny1, x1, y1, x2, y2)) return true;
    if (LineIntersect(rnx1, rny2, rnx1, rny1, x2, y2, x3, y3)) return true;
    if (LineIntersect(rnx1, rny2, rnx1, rny1, x3, y3, x1, y1)) return true;

    return false;
}

bool Sprite::TriangleVsTriangle(float ax1, float ay1, float ax2, float ay2, float ax3, float ay3,
                                float bx1, float by1, float bx2, float by2, float bx3, float by3) {
    // Check if any vertex of A is inside B
    if (PointInTriangle(ax1, ay1, bx1, by1, bx2, by2, bx3, by3)) return true;
    if (PointInTriangle(ax2, ay2, bx1, by1, bx2, by2, bx3, by3)) return true;
    if (PointInTriangle(ax3, ay3, bx1, by1, bx2, by2, bx3, by3)) return true;

    // Check if any vertex of B is inside A
    if (PointInTriangle(bx1, by1, ax1, ay1, ax2, ay2, ax3, ay3)) return true;
    if (PointInTriangle(bx2, by2, ax1, ay1, ax2, ay2, ax3, ay3)) return true;
    if (PointInTriangle(bx3, by3, ax1, ay1, ax2, ay2, ax3, ay3)) return true;

    // Check edge intersections (3 edges of A vs 3 edges of B)
    if (LineIntersect(ax1, ay1, ax2, ay2, bx1, by1, bx2, by2)) return true;
    if (LineIntersect(ax1, ay1, ax2, ay2, bx2, by2, bx3, by3)) return true;
    if (LineIntersect(ax1, ay1, ax2, ay2, bx3, by3, bx1, by1)) return true;

    if (LineIntersect(ax2, ay2, ax3, ay3, bx1, by1, bx2, by2)) return true;
    if (LineIntersect(ax2, ay2, ax3, ay3, bx2, by2, bx3, by3)) return true;
    if (LineIntersect(ax2, ay2, ax3, ay3, bx3, by3, bx1, by1)) return true;

    if (LineIntersect(ax3, ay3, ax1, ay1, bx1, by1, bx2, by2)) return true;
    if (LineIntersect(ax3, ay3, ax1, ay1, bx2, by2, bx3, by3)) return true;
    if (LineIntersect(ax3, ay3, ax1, ay1, bx3, by3, bx1, by1)) return true;

    return false;
}

// Check if point (px,py) lies on segment (ax1,ay1)-(ax2,ay2)
static bool OnSegment(float ax1, float ay1, float ax2, float ay2, float px, float py) {
    return (std::min(ax1, ax2) <= px && px <= std::max(ax1, ax2) &&
            std::min(ay1, ay2) <= py && py <= std::max(ay1, ay2));
}

// ============================================================================
// Geometry helpers
// ============================================================================

bool Sprite::PointInTriangle(float px, float py,
                             float x1, float y1, float x2, float y2, float x3, float y3) {
    float d1 = Cross2D(px, py, x1, y1, x2, y2);
    float d2 = Cross2D(px, py, x2, y2, x3, y3);
    float d3 = Cross2D(px, py, x3, y3, x1, y1);

    bool has_neg = (d1 < 0) || (d2 < 0) || (d3 < 0);
    bool has_pos = (d1 > 0) || (d2 > 0) || (d3 > 0);

    return !(has_neg && has_pos);
}

bool Sprite::LineIntersect(float ax1, float ay1, float ax2, float ay2,
                           float bx1, float by1, float bx2, float by2) {
    float d1 = Cross2D(bx1, by1, bx2, by2, ax1, ay1);
    float d2 = Cross2D(bx1, by1, bx2, by2, ax2, ay2);
    float d3 = Cross2D(ax1, ay1, ax2, ay2, bx1, by1);
    float d4 = Cross2D(ax1, ay1, ax2, ay2, bx2, by2);

    if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
        ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
        return true;
    }

    // Collinear cases
    if (fabsf(d1) < 1e-6f && OnSegment(bx1, by1, bx2, by2, ax1, ay1)) return true;
    if (fabsf(d2) < 1e-6f && OnSegment(bx1, by1, bx2, by2, ax2, ay2)) return true;
    if (fabsf(d3) < 1e-6f && OnSegment(ax1, ay1, ax2, ay2, bx1, by1)) return true;
    if (fabsf(d4) < 1e-6f && OnSegment(ax1, ay1, ax2, ay2, bx2, by2)) return true;

    return false;
}

float Sprite::Cross2D(float ox, float oy, float ax, float ay, float bx, float by) {
    return (ax - ox) * (by - oy) - (ay - oy) * (bx - ox);
}

// ============================================================================
// Sprite array utilities
// ============================================================================

void Sprite_UpdateArray(std::vector<Sprite*>& sprites) {
    for (auto& sp : sprites) {
        if (!sp->IsVanished()) {
            // Default update does nothing - user overrides in Ruby
        }
    }
}

void Sprite_DrawArray(std::vector<Sprite*>& sprites) {
    for (auto& sp : sprites) {
        if (!sp->IsVanished()) {
            sp->Draw();
        }
    }
}

void Sprite_CleanArray(std::vector<Sprite*>& sprites) {
    sprites.erase(
        std::remove_if(sprites.begin(), sprites.end(),
                       [](Sprite* sp) { return sp->IsVanished(); }),
        sprites.end());
}

bool Sprite_CheckArrays(std::vector<Sprite*>& shooters, std::vector<Sprite*>& targets) {
    bool hit = false;
    for (auto& s : shooters) {
        if (s->IsVanished() || !s->collision_enable) continue;
        for (auto& t : targets) {
            if (t->IsVanished() || !t->collision_enable) continue;
            if (s->Collide(t)) {
                hit = true;
                // In DXRuby, this calls shot/hit callbacks
                // For C API, we just return true
            }
        }
    }
    return hit;
}

} // namespace dxruby
