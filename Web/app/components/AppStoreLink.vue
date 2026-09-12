<script setup lang="ts">
import { APP_STORE_URL } from '~/utils/appStore'
</script>

<template><a :href="APP_STORE_URL"><slot /></a></template>