# Cross-section interpolation done exactly as GENIE does it, so that NuGENIE gives
# the same numbers as GENIE itself (Spline::Evaluate in Framework/Numerical/Spline.cxx):
#
# - between two non-zero knots: ROOT's TSpline3 cubic spline, built with option "0",
#   which means "not-a-knot" conditions at both ends (de Boor, "A Practical Guide to
#   Splines", routine CUBSPL)
# - next to a zero-valued knot: a straight line, so the cubic can't swing below zero
#   at a threshold
# - between two zero-valued knots: 0
# - outside the knots: 0
#
# "Zero" means |σ| < 0.001 * eps(Float64), as in GENIE's utils::math::AreEqual

const ZERO_XSEC = 0.001 * eps(Float64)

"""
    XSecSpline(energies, xsecs)

A cross-section spline through the knots `(energies[i], xsecs[i])`, interpolated
exactly like GENIE's `genie::Spline`. Call it with an energy to evaluate it:

```julia
σ = XSecSpline(energies, xsecs)
σ(1.5)              # cross section at 1.5 GeV, same units as `xsecs`
σ.(0.5:0.5:5.0)     # at many energies (broadcasting)
```

Energies must be strictly increasing, with at least 2 knots. Outside the knots
the spline is 0, like GENIE's.
"""
struct XSecSpline
    energies::Vector{Float64}
    xsecs::Vector{Float64}
    # In piece i, between knots i and i+1, with t = E - energies[i]:
    #     σ(E) = xsecs[i] + t * (b[i] + t * (c[i] + t * d[i]))
    b::Vector{Float64}
    c::Vector{Float64}
    d::Vector{Float64}

    function XSecSpline(energies::AbstractVector{<:Real}, xsecs::AbstractVector{<:Real})
        n = length(energies)
        n == length(xsecs) || throw(ArgumentError(
            "got $n energies but $(length(xsecs)) cross sections"))
        n >= 2 || throw(ArgumentError("a spline needs at least 2 knots, got $n"))
        all(diff(energies) .> 0) ||
            throw(ArgumentError("knot energies must be strictly increasing"))
        x = Vector{Float64}(energies)       # copies, so the spline owns its knots
        y = Vector{Float64}(xsecs)
        b, c, d = _notaknot_coefficients(x, y)
        return new(x, y, b, c, d)
    end
end

# The cubic coefficients of every piece. A port of ROOT's TSpline3::BuildCoeff for
# not-a-knot ends, with the same arithmetic in the same order, so the coefficients
# agree with ROOT's. ROOT reuses three arrays for everything; here each quantity
# has its own name.
function _notaknot_coefficients(x::Vector{Float64}, y::Vector{Float64})
    n = length(x)
    h = diff(x)                                    # h[i] = width of piece i
    δ = [(y[i+1] - y[i]) / h[i] for i in 1:n-1]    # slope of the chord over piece i

    # The slopes s[i] of the spline at the knots solve a tridiagonal linear system.
    # It is solved by Gaussian elimination; after the forward pass, row i reads
    #       diag[i] * s[i] + upper[i] * s[i+1] = rhs[i]
    diag, upper, rhs = zeros(n), zeros(n), zeros(n)

    # First row: the not-a-knot condition at the left end (the first two pieces are
    # one and the same cubic)
    if n == 2
        diag[1], upper[1], rhs[1] = 1.0, 1.0, 2 * δ[1]
    else
        diag[1] = h[2]
        upper[1] = h[1] + h[2]
        rhs[1] = ((h[1] + 2 * upper[1]) * δ[1] * h[2] + h[1] * h[1] * δ[2]) / upper[1]
    end

    # Interior rows: continuous second derivative at knot i, eliminating s[i-1]
    for i in 2:n-1
        g = -h[i] / diag[i-1]
        rhs[i] = g * rhs[i-1] + 3 * (h[i-1] * δ[i] + h[i] * δ[i-1])
        diag[i] = g * upper[i-1] + 2 * (h[i-1] + h[i])
        upper[i] = h[i-1]
    end

    # Last row: the not-a-knot condition at the right end
    if n == 2
        rhs[n] = δ[1]           # a straight line: already solved
    else
        if n == 3
            rhs[n] = 2 * δ[2]   # 3 knots: the parabola through them
            diag[n] = 1.0
            g = -1 / diag[n-1]
        else
            g = h[n-2] + h[n-1]
            rhs[n] = ((h[n-1] + 2 * g) * δ[n-1] * h[n-2] + 
                      h[n-1] * h[n-1] * (y[n-1] - y[n-2]) / h[n-2]) / g
            g = -g / diag[n-1]
            diag[n] = h[n-2]
        end
        diag[n] = g * upper[n-1] + diag[n]
        rhs[n] = (g * rhs[n-1] + rhs[n]) / diag[n]
    end

    # Back substitution, from the last knot to the first
    s = zeros(n)
    s[n] = rhs[n]
    for i in n-1:-1:1
        s[i] = (rhs[i] - upper[i] * s[i+1]) / diag[i]
    end

    # Value and slope at both ends of each piece fix its cubic
    c, d = zeros(n - 1), zeros(n - 1)
    for i in 1:n-1
        e = s[i] + s[i+1] - 2 * δ[i]
        c[i] = (δ[i] - s[i] - e) / h[i]
        d[i] = (e / h[i]) / h[i]
    end
    return s[1:n-1], c, d
end

(spl::XSecSpline)(E::Real) = spl(Float64(E))

function (spl::XSecSpline)(E::Float64)
    isnan(E) && throw(DomainError(E, "the energy is NaN"))
    x, y = spl.energies, spl.xsecs
    x[1] <= E <= x[end] || return 0.0
    # The piece that holds E: x[k] < E <= x[k+1], as ROOT's binary search finds it
    k = clamp(searchsortedfirst(x, E) - 1, 1, length(x) - 1)
    leftzero = abs(y[k]) < ZERO_XSEC
    rightzero = abs(y[k+1]) < ZERO_XSEC
    if leftzero && rightzero
        return 0.0
    elseif leftzero || rightzero
        return y[k] + (y[k+1] - y[k]) * (E - x[k]) / (x[k+1] - x[k])
    else
        t = E - x[k]
        return y[k] + t * (spl.b[k] + t * (spl.c[k] + t * spl.d[k]))
    end
end

function Base.show(io::IO, spl::XSecSpline)
    print(io, "XSecSpline(", length(spl.energies), " knots, ",
          first(spl.energies), "-", last(spl.energies), " GeV)")
end
