#ifndef DXRUBY_GL_SPRITE_H_
#define DXRUBY_GL_SPRITE_H_

#include "common.h"
#include <vector>

namespace dxruby {

// Forward declarations
struct Image;
struct RenderTarget;

// ============================================================================
// Collision shape types
// ============================================================================

enum CollisionType {
    COLLISION_NONE = 0,
    COLLISION_POINT,      // [x, y]
    COLLISION_CIRCLE,     // [cx, cy, r]
    COLLISION_RECT,       // [x1, y1, x2, y2]
    COLLISION_TRIANGLE,   // [x1, y1, x2, y2, x3, y3]
};

// Collision shape data (up to 6 floats for triangle)
struct CollisionShape {
    CollisionType type;
    float data[6];  // varies by type

    CollisionShape() : type(COLLISION_NONE) {
        memset(data, 0, sizeof(data));
    }
};

// ============================================================================
// Sprite class
// ============================================================================

class Sprite : public LiveCounted<kLiveSprite> {
public:
    Sprite();
    ~Sprite();

    // Properties
    float x, y, z;
    Image* image;
    RenderTarget* image_rt;  // non-null when sprite image is a RenderTarget
    RenderTarget* target;  // nil = Window's default RenderTarget
    float angle;           // degrees
    float scale_x, scale_y;
    float center_x, center_y;  // -1 = auto (image center)
    int alpha;             // 0-255
    int blend;             // BlendMode enum
    bool visible;
    bool vanished;

    // Collision
    CollisionShape collision;
    // Multi-shape collision (DXRuby collision = [[shape], [shape], ...]):
    // all shapes when there are 2 or more, empty otherwise (then `collision`
    // alone is the shape). Collide tries every shape pair natively.
    std::vector<CollisionShape> collision_list;
    bool collision_enable;
    bool collision_sync;   // sync collision with angle/scale

    // Offset sync: when true, (x, y) is the position of (center_x, center_y)
    // This is the DXRuby offset_sync property
    bool offset_sync;

    // Methods
    void Draw();           // Add to render target's picture list
    void Vanish();
    bool IsVanished() const;

    // Collision detection
    bool Collide(Sprite* other);           // === operator equivalent
    std::vector<Sprite*> Check(Sprite* other);  // check method

    // Get transformed collision shape (applies angle/scale if collision_sync)
    CollisionShape GetTransformedCollision() const;

    // Get AABB bounding box for broad-phase collision
    void GetAABB(float* min_x, float* min_y, float* max_x, float* max_y) const;

    // Helper: set collision from array (like DXRuby's collision=)
    void SetCollisionPoint(float px, float py);
    void SetCollisionCircle(float cx, float cy, float r);
    void SetCollisionRect(float x1, float y1, float x2, float y2);
    void SetCollisionTriangle(float x1, float y1, float x2, float y2, float x3, float y3);
    void SetCollisionDefault();  // Use image bounds [0,0,w,h] (DXRuby parity: exclusive upper)
    void ClearCollision();       // Reset to COLLISION_NONE (fall back to image bounds)
    // Set n shapes at once. counts[i] = number of floats of shape i
    // (2 point, 3 circle, 4 rect, 6 triangle), data = floats concatenated.
    // n == 0 clears. Returns false (shapes unchanged) on an invalid count.
    bool SetCollisionShapes(const int* counts, const float* data, int n);

    // Image helpers (transparently handle Image or RenderTarget source)
    int GetImageWidth() const;
    int GetImageHeight() const;
    bool IsImageDisposed() const;
    bool HasImage() const;

private:
    // Internal collision detection helpers
    static bool CheckCollision(const CollisionShape& a, float ax, float ay,
                               const CollisionShape& b, float bx, float by);
    static bool PointVsPoint(float ax, float ay, float bx, float by);
    static bool PointVsCircle(float px, float py, float cx, float cy, float r);
    static bool PointVsRect(float px, float py, float x1, float y1, float x2, float y2);
    static bool PointVsTriangle(float px, float py,
                                float x1, float y1, float x2, float y2, float x3, float y3);
    static bool CircleVsCircle(float cx1, float cy1, float r1, float cx2, float cy2, float r2);
    static bool CircleVsRect(float cx, float cy, float r, float x1, float y1, float x2, float y2);
    static bool CircleVsTriangle(float cx, float cy, float r,
                                 float x1, float y1, float x2, float y2, float x3, float y3);
    static bool RectVsRect(float ax1, float ay1, float ax2, float ay2,
                           float bx1, float by1, float bx2, float by2);
    static bool RectVsTriangle(float rx1, float ry1, float rx2, float ry2,
                               float x1, float y1, float x2, float y2, float x3, float y3);
    static bool TriangleVsTriangle(float ax1, float ay1, float ax2, float ay2, float ax3, float ay3,
                                   float bx1, float by1, float bx2, float by2, float bx3, float by3);

    // Geometry helpers
    static bool PointInTriangle(float px, float py,
                                 float x1, float y1, float x2, float y2, float x3, float y3);
    static bool LineIntersect(float ax1, float ay1, float ax2, float ay2,
                               float bx1, float by1, float bx2, float by2);
    static float Cross2D(float ox, float oy, float ax, float ay, float bx, float by);
    // DXRuby-parity OBB helpers (strict rotated-rect handling)
    void GetCollisionBase(float* bx, float* by) const;
    void GetSpriteCenter(float* cx, float* cy) const;
    bool IsRotatedRect() const;
    void GetRectWorldCorners(float out[4][2]) const;
    bool GetCircleWorld(float* cx, float* cy, float* r) const;
    static bool PointInQuad(float px, float py, const float q[4][2]);
    static float DistPointSegmentSq(float px, float py,
                                    float ax, float ay, float bx, float by);
    static bool CircleVsQuad(float cx, float cy, float r, const float q[4][2]);
    static bool QuadVsQuad(const float a[4][2], const float b[4][2]);
    static bool QuadVsTriangle(const float q[4][2],
                               float x1, float y1, float x2, float y2,
                               float x3, float y3);
    bool CollideExactOBB(Sprite* other);
    // Collide using the current single `collision` shape of both sprites.
    bool CollideCurrentShapes(Sprite* other);
};

// ============================================================================
// Sprite static utility functions (equivalent to Sprite.update/draw/clean/check)
// ============================================================================

void Sprite_UpdateArray(std::vector<Sprite*>& sprites);
void Sprite_DrawArray(std::vector<Sprite*>& sprites);
void Sprite_CleanArray(std::vector<Sprite*>& sprites);
bool Sprite_CheckArrays(std::vector<Sprite*>& shooters, std::vector<Sprite*>& targets);

} // namespace dxruby

#endif // DXRUBY_GL_SPRITE_H_
