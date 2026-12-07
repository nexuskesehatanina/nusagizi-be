import { SharedArray } from 'k6/data';
import exec from 'k6/execution';
import { CONFIG } from '../config/env.js';

const testData = new SharedArray('nusagizi_test_tokens', function () {
  const raw = open(CONFIG.TEST_DATA_PATH);
  return [JSON.parse(raw)];
});

export function getMotherAccount() {
  const mothers = testData[0].mothers || [];
  if (mothers.length === 0) {
    throw new Error('File token tidak memiliki array "mothers" yang valid.');
  }
  const idx = exec.scenario.iterationInTest % mothers.length;
  return mothers[idx];
}

export function getCaregiverAccount() {
  const caregivers = testData[0].caregivers || [];
  if (caregivers.length === 0) {
    return getMotherAccount();
  }
  const idx = exec.scenario.iterationInTest % caregivers.length;
  return caregivers[idx];
}

export function pickChild(account) {
  const children = (account && account.children) || [];
  if (children.length === 0) {
    return null;
  }
  const idx = exec.scenario.iterationInTest % children.length;
  return children[idx];
}

export function pickRecipe(child) {
  const recipes = (child && child.recipes) || [];
  if (recipes.length === 0) {
    return null;
  }
  const idx = exec.scenario.iterationInTest % recipes.length;
  return recipes[idx];
}

export function authHeaders(token) {
  return {
    Authorization: `Bearer ${token}`,
    'Content-Type': 'application/json',
    Accept: 'application/json',
  };
}
