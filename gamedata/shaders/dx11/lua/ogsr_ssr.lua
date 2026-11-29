local function trace_pass(shader, history)
	shader:begin("ogsr_ssr")
	shader:dx10texture("s_position", "$user$position")
	shader:dx10texture("s_diffuse", "$user$albedo")
	shader:dx10texture("ssr_image", history)
	shader:dx10texture("s_rimage", "$user$reflection")
	shader:dx10texture("s_vollight", "$user$volumetric1")
	shader:dx10texture("env_s0", "$user$env_s0")
	shader:dx10texture("env_s1", "$user$env_s1")
	shader:dx10texture("sky_s0", "$user$sky0")
	shader:dx10texture("sky_s1", "$user$sky1")
	shader:dx10sampler("smp_base")
	shader:dx10sampler("smp_nofilter")
	shader:dx10sampler("smp_linear")
end

local function combine_pass(shader, reflection)
	shader:begin("stub_screen_space", "ogsr_ssr_combine")
		:zb(false, false)
	shader:dx10texture("s_rimage", "$user$reflection")
	shader:dx10texture("ssr_image", reflection)
	shader:dx10sampler("smp_nofilter")
	shader:dx10sampler("smp_linear")
end

function element_0(shader)
	trace_pass(shader, "$user$ssr1")
end

function element_1(shader)
	combine_pass(shader, "$user$ssr2")
end

function element_2(shader)
	trace_pass(shader, "$user$ssr2")
end

function element_3(shader)
	combine_pass(shader, "$user$ssr1")
end
