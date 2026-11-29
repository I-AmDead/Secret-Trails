local function blur_pass(shader, source)
	shader:begin("ogsr_blur")
	shader:dx10texture("s_image", source)
	shader:dx10texture("s_position", "$user$position")
	shader:dx10sampler("smp_rtlinear")
end

function element_0(shader)
	blur_pass(shader, "$user$backbuffer")
end

function element_1(shader)
	blur_pass(shader, "$user$blur_h_2")
end

function element_2(shader)
	blur_pass(shader, "$user$backbuffer")
end

function element_3(shader)
	blur_pass(shader, "$user$blur_h_4")
end

function element_4(shader)
	blur_pass(shader, "$user$backbuffer")
end

function element_5(shader)
	blur_pass(shader, "$user$blur_h_8")
end
