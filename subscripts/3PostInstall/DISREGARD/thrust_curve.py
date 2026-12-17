#!/usr/bin/python

import numpy as np
import yaml
import math
import sys
import os

use_linear_term = False
g = 9.81

if len(sys.argv) == 1 or (len(sys.argv) == 2 and sys.argv[1] == "-"):
    measured_values = yaml.safe_load(sys.stdin)
elif len(sys.argv) == 2:
    with open(sys.argv[1], 'r') as file:
        measured_values = yaml.safe_load(file)
else:
    sys.exit(1)

if not isinstance(measured_values, dict):
    sys.exit(1)

if 'mass' not in measured_values or 'num_motors' not in measured_values:
    sys.exit(1)

num_motors = measured_values['num_motors']
mass = list(measured_values['mass'])
throttle = []

if 'throttle' in measured_values:
    throttle = list(measured_values['throttle'])
elif ('pwm_min' in measured_values) and ('pwm_max' in measured_values) and ('pwm_throttle' in measured_values):
    pwm_min = measured_values['pwm_min']
    pwm_max = measured_values['pwm_max']
    pwm_throttle = measured_values['pwm_throttle']
    for i in pwm_throttle:
        throttle.append((i - pwm_min) / (pwm_max - pwm_min))
else:
    sys.exit(1)

if use_linear_term:
    mass.append(0.0)
    throttle.append(0.0)

if len(mass) != len(throttle) or len(mass) == 0:
    sys.exit(1)

mass_per_motor = [m / num_motors for m in mass]

A = np.ones((len(mass), 3))

for idx, x in enumerate(mass_per_motor):
    A[idx, 0] = math.sqrt(x * g)
    if use_linear_term:
        A[idx, 1] = x * g
    else:
        A[idx, 1] = 0.0
    A[idx, 2] = 1.0

B = np.array(throttle)
C = np.linalg.lstsq(A, B, rcond=None)

ka = C[0][0]
kb = C[0][1]
kc = C[0][2]

rounded_ka = f"{ka:.6f}"
rounded_kb = f"{kb:.6f}"
rounded_kc = f"{kc:.6f}"

print_motors = num_motors
if num_motors == 1:
    print_motors = 4

if use_linear_term:
    data = {
        'thrust_params': {
            'n_motors': int(print_motors),
            'k_quad': rounded_ka,
            'k_lin': rounded_kb,
            'k_const': rounded_kc,
        }
    }

    with open('tmp.yaml', 'w') as outfile:
        outfile.write('# THIS VERSION OF THRUST CURVE IS NOT YET IMPLEMENTED IN THE MRS UAV SYSTEM\n')
        outfile.write('# DO NOT USE\n\n')
        outfile.write('# Thrust curve parameters\n')
        outfile.write('# k_quad - quadratic term\n')
        outfile.write('# k_lin - linear term\n')
        outfile.write('# k_const - constant term\n')
        outfile.write('# n_motors - number of motors on the UAV\n\n')
        yaml.dump(data, outfile, default_style=None, default_flow_style=False)
else:
    data = {
        'motor_params': {
            'n_motors': int(print_motors),
            'a': rounded_ka,
            'b': rounded_kc,
        }
    }

    with open('tmp.yaml', 'w') as outfile:
        outfile.write('# Motor thrust curve parameters\n')
        outfile.write('# a - quadratic term\n')
        outfile.write('# b - constant term\n')
        outfile.write('# n_motors - number of motors on the UAV\n\n')
        yaml.dump(data, outfile, default_style=None, default_flow_style=False)

with open('tmp.yaml', 'r') as infile, open('platform.yaml', 'w') as outfile:
    content = infile.read()
    content = content.replace("'", "")
    outfile.write(content)

os.remove("tmp.yaml")

if not os.path.isfile("platform.yaml"):
    sys.exit(1)
