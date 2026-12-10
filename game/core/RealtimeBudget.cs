using System;
using System.Numerics;

namespace PlayerCareer.Core
{
    /// <summary>Allocation-free shadow pose calculation; an engine adapter applies the returned values.</summary>
    public readonly struct BlobShadowPose
    {
        public Vector3 Position { get; }
        public float UniformScale { get; }
        public float Alpha { get; }

        public BlobShadowPose(Vector3 position, float uniformScale, float alpha)
        {
            Position = position;
            UniformScale = uniformScale;
            Alpha = alpha;
        }
    }

    public static class BlobShadowFollower
    {
        /// <param name="targetPosition">Target world position in the engine's coordinate system.</param>
        /// <param name="heightAboveGround">Vertical distance above the pitch plane (subtract pitch height; use the engine's up axis).</param>
        public static BlobShadowPose Calculate(
            Vector3 targetPosition,
            float heightAboveGround,
            float groundCoordinate,
            bool verticalAxisIsZ,
            float baseScale = 0.34f,
            float spreadPerMetre = 0.075f,
            float alphaFalloffPerMetre = 0.18f)
        {
            float height = Math.Max(0f, heightAboveGround);
            Vector3 position = targetPosition;
            if (verticalAxisIsZ)
                position.Z = groundCoordinate;
            else
                position.Y = groundCoordinate;

            float scale = baseScale * (1f + spreadPerMetre * height);
            float alpha = 1f / (1f + alphaFalloffPerMetre * height);
            return new BlobShadowPose(position, scale, alpha);
        }
    }

    /// <summary>A tactical/decision unit called at a lower cadence than the 60 Hz movement/physics loop.</summary>
    public interface IAiThinker
    {
        void Think(float thinkDeltaSeconds, long physicsFrame);
    }

    /// <summary>
    /// Spreads per-player tactical decisions across fixed physics frames.
    /// Registration may allocate; TickPhysics must not allocate. At 60 Hz physics and 15 Hz AI,
    /// approximately 5–6 of 22 players are reconsidered each physics frame.
    /// </summary>
    public sealed class StaggeredAiScheduler
    {
        private IAiThinker?[] _thinkers = new IAiThinker?[32];
        private int _count;
        private int _cursor;
        private float _workFraction;
        private long _physicsFrame;
        private readonly float _physicsHz;
        private readonly float _thinkHz;

        public StaggeredAiScheduler(float physicsHz = 60f, float thinkHz = 15f)
        {
            if (physicsHz <= 0f) throw new ArgumentOutOfRangeException(nameof(physicsHz));
            if (thinkHz <= 0f || thinkHz > physicsHz) throw new ArgumentOutOfRangeException(nameof(thinkHz));
            _physicsHz = physicsHz;
            _thinkHz = thinkHz;
        }

        public void Register(IAiThinker thinker)
        {
            if (thinker == null) throw new ArgumentNullException(nameof(thinker));
            if (_count == _thinkers.Length)
            {
                var expanded = new IAiThinker?[_thinkers.Length * 2];
                Array.Copy(_thinkers, expanded, _thinkers.Length);
                _thinkers = expanded;
            }
            _thinkers[_count++] = thinker;
        }

        /// <summary>Call exactly once from the fixed 60 Hz simulation step. No temporary collections/delegates.</summary>
        public void TickPhysics()
        {
            _physicsFrame++;
            if (_count == 0) return;

            _workFraction += (_count * _thinkHz) / _physicsHz;
            int due = (int)_workFraction;
            _workFraction -= due;
            float thinkDelta = 1f / _thinkHz;
            for (int i = 0; i < due; i++)
            {
                IAiThinker? thinker = _thinkers[_cursor];
                _cursor++;
                if (_cursor == _count) _cursor = 0;
                thinker?.Think(thinkDelta, _physicsFrame);
            }
        }
    }
}
