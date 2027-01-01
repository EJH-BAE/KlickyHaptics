// All dimensions relative to the tile's half-width. The front follows AppIcon.png:
// 766 px white tile, 574 px frame, 389 px opening and 296 px cross.
function createKlickyModel(canvas) {
  const gl = canvas.getContext('webgl', { alpha: true, antialias: true, depth: true })
  if (!gl) return null

  const program = gl.createProgram()
  function shader(type, source) {
    const part = gl.createShader(type)
    gl.shaderSource(part, source)
    gl.compileShader(part)
    if (!gl.getShaderParameter(part, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(part))
    gl.attachShader(program, part)
    gl.deleteShader(part)
  }

  shader(gl.VERTEX_SHADER, `
    attribute vec3 point, normal;
    attribute vec2 part;
    uniform vec3 angles, deck;
    uniform vec2 size;
    uniform float spread, press;
    varying vec3 N, P, local;
    varying float material;

    vec3 rotate(vec3 p, vec3 a) {
      vec3 c = cos(a), s = sin(a);
      p.xz = mat2(c.y, -s.y, s.y, c.y) * p.xz;
      p.yz = mat2(c.x, s.x, -s.x, c.x) * p.yz;
      p.xy = mat2(c.z, s.z, -s.z, c.z) * p.xy;
      return p;
    }
    void main() {
      local = point;
      material = part.x;
      vec3 p = point;
      vec3 pose = angles;
      float scale = mix(1., .343, deck.x);
      if (material < 4.5) {
        // Distribute compression evenly between the two ends of the spring.
        float stroke = part.x > 3.5 ? .72 * (part.y + .54) / 1.26 : max(0., part.y);
        p.z += part.y * spread - stroke * press;
        P = rotate(p, pose);
        // The icon turns around its own centre, above a stationary socket.
        P += rotate(vec3(0., 0., .83 - .67 * deck.y), vec3(-.68, -.48, .08)) * deck.x;
      } else {
        pose = vec3(-.68, -.48, .08);
        scale = .343;
        P = rotate(p, pose);
      }
      P *= scale;
      N = rotate(normal, pose);
      gl_Position = vec4(P.xy * size + vec2(-.08, .09) * deck.x, -0.23 * P.z, 1.0 - P.z / 6.0);
    }
  `)
  shader(gl.FRAGMENT_SHADER, `
    precision highp float;
    varying vec3 N, P, local;
    varying float material;
    uniform float spread;
    uniform vec3 deck;
    uniform sampler2D legends;
    uniform vec3 tint;
    uniform float dark;
    void main() {
      vec3 n = normalize(N);
      vec3 v = normalize(vec3(0., 0., 6.) - P);
      vec3 r = reflect(-v, n);
      float key = max(0., dot(n, normalize(vec3(-.46, .78, .94))));
      float fill = max(0., dot(n, normalize(vec3(.84, .2, .45))));
      float edge = pow(1. - clamp(dot(n, v), 0., 1.), 3.);
      float strip = smoothstep(.94, .996, dot(r, normalize(vec3(.15, .95, .27))));
      float left = smoothstep(.86, .999, dot(r, normalize(vec3(-.94, .18, .36))));
      float glint = smoothstep(.92, 1., dot(r, normalize(vec3(.88, -.24, .2))));
      vec3 white = vec3(.947, .971, 1.);
      vec3 color = white * (.67 + key * .32 + fill * .13);
      color -= vec3(.14, .10, .02) * (1. - key) * (1. - fill);
      if (material < .5) {
        // Contact shadows on the ceramic, following the raised rim and stem.
        vec2 q = abs(local.xy - vec2(.018, -.026));
        float d = max(max(q.x, q.y) - .75, (q.x + q.y - 1.27) * .707);
        d = max(d, .508 - pow(pow(q.x, 6.) + pow(q.y, 6.), 1./6.));
        float crossDist = max(max(q.x, q.y) - .385, min(q.x, q.y) - .132);
        float ao = exp(-max(0., min(d, crossDist)) * 24.);
        color -= vec3(.23, .17, .055) * ao * max(0., n.z) * exp(-4. * spread);
      } else if (material < 1.5) {
        color = mix(tint * vec3(.28, .25, .57), tint,
          clamp(.05 + .91 * key + .41 * fill, 0., 1.));
        color += vec3(.02, .075, .08) * (local.y + .18);
        color += vec3(.0, .12, .18) * smoothstep(.25, .91, r.y);
        // Satin, brushed and polished finishes for the three preview stems.
        float sheen = tint.b > .8 ? 1. : (tint.r > .9 ? .38 : .64);
        color += vec3(.12, .26, .45) * edge * sheen;
        strip *= sheen;
        glint *= sheen;
      } else if (material > 4.5) {
        // Aluminium case, recessed switch plate and sculpted keycaps.
        float rim = pow(1. - max(0., dot(n, v)), 3.);
        if (material < 5.5) {
          color = vec3(.73, .78, .87) * (.72 + .27 * key + .23 * fill);
          color += .085 * sin(28. * r.y) * (1. - smoothstep(-.59, -.52, local.z));
          color += .21 * smoothstep(.6, 1., r.y) + .24 * rim;
        } else if (material < 6.5) {
          color = vec3(.12, .17, .26) * (.45 + key);
        } else if (material < 7.5) {
          color = tint * (.55 + .52 * key) + .16 * rim;
        } else {
          float i = floor(material - 7.5);
          vec2 pos = vec2(mod(i, 3.) - 1., 1. - floor(i / 3.)) * 2.2;
          if (i == 7.) pos.x = 1.1;
          vec2 uv = local.xy - pos;
          float face = smoothstep(.015, .09, local.z);
          float ao = smoothstep(-.53, -.01, local.z);
          vec3 cap = mix(vec3(.66,.73,.86), vec3(.975,.986,1.), face);
          color = cap * (.49 + .38 * key + .24 * fill + .12 * ao);
          color += .026 * uv.y + .05 * rim;
          color -= vec3(.24,.23,.19) * (1. - ao);
          float contact = 1. - smoothstep(.95, 2.55, length(local.xy - vec2(.25,-.38)));
          color -= vec3(.18,.14,.065) * contact;
          vec2 cell = vec2(mod(i, 4.), floor(i / 4.));
          vec2 label = clamp(uv * vec2(.5, -.5) + .5, .01, .99);
          float ink = texture2D(legends, (cell + label) * .25).a;
          color = mix(color, color * vec3(.18,.235,.34), dark);
          color = mix(color, mix(vec3(.22,.295,.43), white, dark), ink * face);
          float wave = max(0., 1. - abs(length(local.xy) - deck.z * 5.5) * 1.4);
          color = mix(color, mix(vec3(.04,.44,1.), tint, .22), .84 * wave * (1. - deck.z));
        }
        color += (.55 * strip + .31 * left + .39 * glint) * vec3(.88,.94,1.);
        float opacity = smoothstep(.05, .95, deck.x);
        gl_FragColor = vec4(color * opacity, opacity);
        return;
      } else if (material < 2.5 || material > 3.5) {
        float sky = smoothstep(-.26, .38, r.y);
        color = mix(vec3(.24,.32,.49), vec3(.97,.99,1.), sky);
        color += .33 * smoothstep(.75,1.,abs(r.x));
      } else {
        color = vec3(.035,.082,.21) * (.58 + key + fill);
      }
      color += vec3(.94,.98,1.) * (.84 * strip + .61 * left + .57 * glint + .22 * edge);
      gl_FragColor = vec4(color, 1.);
    }
  `)
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(program))
  gl.useProgram(program)

  const vertices = [], indices = []
  const tau = Math.PI * 2
  const count = 256
  const circle = radius => Array.from({length: count}, (_, i) => {
    const a = tau * i / count
    const x = Math.cos(a), y = Math.sin(a)
    const t = radius(x, y)
    return [x * t, y * t]
  })
  const tile = (size, power = 4.6) => circle((x,y) =>
    size / (Math.abs(x) ** power + Math.abs(y) ** power) ** (1 / power))

  // Round both the inner and outer corners, then intersect radial spokes with
  // the contour so the frame and its opening have matching vertex indices.
  function outline(points, trim) {
    const loop = []
    points.forEach(([x,y], i) => {
      function toward([u,v]) {
        const t = trim / Math.hypot(u-x, v-y)
        return [(u-x)*t, (v-y)*t]
      }
      const [a,b] = toward(points[(i+points.length-1)%points.length])
      const [c,d] = toward(points[(i+1)%points.length])
      for (let j=0; j<=10; j++) {
        const t = j/10
        loop.push([x + a*(1-t)**2 + c*t*t, y + b*(1-t)**2 + d*t*t])
      }
    })
    return circle((dx,dy) => {
      for (let i=0; i<loop.length; i++) {
        const [x,y] = loop[i], [a,b] = loop[(i+1)%loop.length]
        const det = dx*(b-y)-dy*(a-x)
        if (Math.abs(det) < 1e-8) continue
        const u = (x*dy - y*dx) / det
        const t = (x*b - y*a) / det
        if (u >= -1e-6 && u <= 1.000001 && t > 0) return t
      }
      throw Error('Open contour')
    })
  }
  function vertex(x,y,z,nx,ny,nz,material,lift) {
    vertices.push(x,y,z,nx,ny,nz,material,lift)
    return vertices.length/8 - 1
  }
  function band(a,b,n=count) {
    for (let i=0; i<n; i++) {
      const j=(i+1)%n
      indices.push(a+i,a+j,b+j, a+i,b+j,b+i)
    }
  }
  function solid(path, low, high, bevel, material, lift, hole) {
    function wall(loop, sign) {
      const profile = loop.map(([x,y],i) => {
        const [a,b]=loop[(i+count-1)%count], [c,d]=loop[(i+1)%count]
        const k=sign/Math.hypot(d-b,c-a)
        return [x,y,(d-b)*k,(a-c)*k]
      })
      const sides=[]
      for (const top of [-1,1]) {
        for (let step=0; step<=5; step++) {
          const angle=(top<0 ? step-5 : step)*Math.PI/10
          const c=Math.cos(angle), s=Math.sin(angle)
          const z=(top<0 ? low+bevel : high-bevel) + s*bevel
          const start=vertices.length/8
          const inset=bevel*(1-c)
          for (const [x,y,nx,ny] of profile) {
            vertex(x-nx*inset,y-ny*inset,z,nx*c,ny*c,s,material,lift)
          }
          if (sides.length) band(sides[sides.length-1],start)
          sides.push(start)
        }
      }
      return [sides[0],sides[sides.length-1]]
    }
    const outside = wall(path, 1)
    if (hole) {
      const inside = wall(hole,-1)
      band(outside[0],inside[0])
      band(outside[1],inside[1])
    } else {
      outside.forEach((edge,i) => {
        const center=vertex(0,0,i ? high : low,0,0,i ? 1 : -1,material,lift)
        for (let j=0;j<count;j++) indices.push(center,edge+j,edge+(j+1)%count)
      })
    }
  }
  const outer = .75, bevel = .535, arm = .132, tip = .386
  const rim = outline([[outer,bevel],[bevel,outer],[-bevel,outer],[-outer,bevel],
    [-outer,-bevel],[-bevel,-outer],[bevel,-outer],[outer,-bevel]],.048)
  const plus = outline([[tip,arm],[arm,arm],[arm,tip],[-arm,tip],[-arm,arm],[-tip,arm],
    [-tip,-arm],[-arm,-arm],[-arm,-tip],[arm,-tip],[arm,-arm],[tip,-arm]],.052)
  solid(tile(.99),-.207,-.085,.05,2,-.54)
  solid(tile(.986),-.103,-.061,.01,3,-.54)
  solid(tile(1),-.087,.135,.069,0,-.54)
  solid(rim,.129,.222,.023,1,.02,tile(.508,6.2))
  solid(plus,.153,.311,.026,1,.72)
  solid(plus.map(([x,y])=>[x*.59,y*.59]),-.219,-.203,.007,1,-.54)
  // Recessed seat and a chamfered collar beneath the stem.
  solid(circle(()=>.122),.116,.143,.008,3,-.54)
  solid(circle(()=>.166),.098,.15,.012,2,-.54,circle(()=>.12))
  // A coiled metal spring stretches with the cap as the assembly opens.
  for (let i=0; i<=240; i++) {
    const f=i/240, t=tau*6*f
    const x=Math.cos(t), y=Math.sin(t)
    const start=vertices.length/8
    for (let j=0;j<10;j++) {
      const c=Math.cos(tau*j/10), s=Math.sin(tau*j/10)
      const radius=.105 + .019*c
      vertex(x*radius,y*radius,.131+.043*f+.019*s,x*c,y*c,s,4,-.54+1.26*f)
    }
    if (i) band(start-10,start,10)
  }
  const iconIndices = indices.length
  // Each row describes a rounded rectangle at one height along the bevel.
  function shell(cx, cy, material, extraWidth, rows) {
    const segments = 16, n = (segments + 1) * 4
    let last
    for (const [w, z, radius, angle] of rows) {
      const start = vertices.length / 8
      for (let corner = 0; corner < 4; corner++) {
        const x = cx + (corner === 1 || corner === 2 ? -1 : 1) * (w + extraWidth - radius)
        const y = cy + (corner < 2 ? 1 : -1) * (w - radius)
        for (let i = 0; i <= segments; i++) {
          const a = (corner + i / segments) * tau / 4
          const u = Math.cos(a), v = Math.sin(a)
          vertex(x + u * radius, y + v * radius, z,
            u * Math.cos(angle), v * Math.cos(angle), Math.sin(angle), material, 0)
        }
      }
      if (last != null) band(last, start, n)
      last = start
    }
    const center = vertex(cx, cy, rows[rows.length - 1][1], 0, 0, 1, material, 0)
    for (let j = 0; j < n; j++) indices.push(center, last + j, last + (j + 1) % n)
  }
  shell(0, 0, 5, 0, [
    [3.38,-1.06,.51,-1.26], [3.49,-1.02,.62,-.72], [3.52,-.94,.65,0],
    [3.52,-.54,.65,0], [3.49,-.49,.62,.94], [3.45,-.48,.58,1.57]
  ])
  shell(0, 0, 6, 0, [[3.32,-.47,.42,1.57]])
  shell(0, 0, 7, 0, [[.78,-.47,.2,0], [.78,.41,.2,0], [.71,.46,.16,1.57]])
  const cap = [
    [1.072,-.46,.31,0], [1.062,-.37,.30,.21], [.99,-.035,.26,.21],
    [.968,.025,.25,.54], [.93,.072,.23,.96], [.88,.095,.21,1.32],
    [.825,.105,.20,1.57], [.75,.104,.18,1.62], [.55,.092,.15,1.63]
  ]
  for (const i of [0, 1, 2, 3, 5, 6, 7]) {
    const wide = i === 7
    shell(wide ? 1.1 : (i % 3 - 1) * 2.2, (1 - Math.floor(i / 3)) * 2.2,
      8 + i, wide ? 1.1 : 0, cap)
  }

  // Vector legends keep the modifier keys independent of installed symbol fonts.
  const atlas = document.createElement('canvas')
  atlas.width = atlas.height = 512
  const ctx = atlas.getContext('2d')
  if (!ctx) throw Error('Missing 2D canvas')
  ctx.lineWidth = 4
  ctx.lineJoin = ctx.lineCap = 'round'
  function legend(i, path) {
    ctx.setTransform(1, 0, 0, 1, i % 4 * 128 + 64, Math.floor(i / 4) * 128 + 64)
    ctx.stroke(new Path2D(path))
  }
  ctx.textAlign = 'center'
  ctx.font = '500 33px -apple-system, sans-serif'
  ctx.fillText('esc', 64, 74)
  legend(1, 'M-21 -15h12l17 30h13M7 -15h14')
  legend(2, 'M-24 0l12 -15h32q4 0 4 4v22q0 4 -4 4h-32zM-3 -7l14 14m0 -14l-14 14')
  legend(3, 'M-20 1L0 -19L20 1H10V17H-10V1Z')
  legend(5, 'M21 -14V5H-20M-9 -6L-20 5L-9 16')
  legend(6, 'M-10 -10V-17A7 7 0 1 0 -17 -10H17A7 7 0 1 0 10 -17V17A7 7 0 1 0 17 10H-17A7 7 0 1 0 -10 17Z')
  legend(7, 'M-38 -5V5H38V-5')
  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture())
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, atlas)
  gl.generateMipmap(gl.TEXTURE_2D)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR)
  if (vertices.length/8>65535) throw Error('Icon mesh too large')
  const buffer=gl.createBuffer()
  gl.bindBuffer(gl.ARRAY_BUFFER,buffer)
  gl.bufferData(gl.ARRAY_BUFFER,new Float32Array(vertices),gl.STATIC_DRAW)
  for (const [name,length,offset] of [['point',3,0],['normal',3,12],['part',2,24]]) {
    const index=gl.getAttribLocation(program,name)
    gl.enableVertexAttribArray(index)
    gl.vertexAttribPointer(index,length,gl.FLOAT,false,32,offset)
  }
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,gl.createBuffer())
  gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,new Uint16Array(indices),gl.STATIC_DRAW)
  gl.enable(gl.DEPTH_TEST)
  const uniform = name => gl.getUniformLocation(program,name)
  const angles=uniform('angles'), size=uniform('size'), spread=uniform('spread'), press=uniform('press')
  const deck = uniform('deck'), tint = uniform('tint'), night = uniform('dark')
  const stems = [[.97, .15, .24], [.78, .41, .21], [.075, .465, 1]]
  return ({yaw,pitch,roll,zoom,open,push,board=0,depth=0,wave=1,selected=2,dark=false}) => {
    const pixels=Math.min(canvas.width,canvas.height)*.689*zoom
    gl.viewport(0,0,canvas.width,canvas.height)
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT)
    gl.uniform3f(angles,pitch,yaw,roll)
    gl.uniform2f(size,pixels/canvas.width,pixels/canvas.height)
    gl.uniform1f(spread,open)
    gl.uniform1f(press,push)
    gl.uniform3f(deck, board, depth, wave)
    gl.uniform3f(tint, ...stems[selected])
    gl.uniform1f(night, dark ? 1 : 0)
    // As the switch lifts out, the fading plate must not occlude its underside.
    if (board > 0 && board < 1) {
      gl.drawElements(gl.TRIANGLES, indices.length - iconIndices, gl.UNSIGNED_SHORT, iconIndices * 2)
      gl.clear(gl.DEPTH_BUFFER_BIT)
    }
    gl.drawElements(gl.TRIANGLES, board === 1 ? indices.length : iconIndices, gl.UNSIGNED_SHORT, 0)
  }
}
