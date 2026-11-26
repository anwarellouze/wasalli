package com.wasalli;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;
import org.springframework.scheduling.annotation.EnableScheduling;

/**
 * Point d'entrée du backend centralisé de la plateforme de livraison de repas Wasalli.
 */
@SpringBootApplication
@EnableScheduling
@ConfigurationPropertiesScan
public class WasalliApplication {

    public static void main(String[] args) {
        SpringApplication.run(WasalliApplication.class, args);
    }
}
